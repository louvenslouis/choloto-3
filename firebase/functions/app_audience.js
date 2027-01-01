const {createHash} = require("node:crypto");
const {HttpsError} = require("firebase-functions/v1/https");

const halfHour = 30 * 60 * 1000;
const periods = [1, 7, 30, 90];
const installation = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const haiti = new Intl.DateTimeFormat("en-CA", {
  timeZone: "America/Port-au-Prince",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  hourCycle: "h23",
});

function localTime(ms) {
  const parts = Object.fromEntries(haiti.formatToParts(ms).map((p) => [p.type, p.value]));
  return {day: [parts.year, parts.month, parts.day].join("-"), hour: Number(parts.hour)};
}

const shift = (day, n) => new Date(Date.parse(day) + n * 86400000).toISOString().slice(0, 10);

function audiencePeriod(days, since, {day, hour}) {
  const requested = shift(day, 1 - days);
  const start = since > requested ? since : requested;
  const hourly = days === 1;
  const length = hourly ? hour + 1 : 1 + (Date.parse(day) - Date.parse(start)) / 86400000;
  const trend = {start, signedIn: Array(length).fill(0), signedOut: Array(length).fill(0)};
  const totals = {visitors: 0, signedIn: 0, guests: 0, newUsers: 0, sessions: 0, trend};
  // Resolve dates once per report, not once per installation and day.
  const indices = new Map();
  if (!hourly) {
    for (let i = 0; i < length; i++) indices.set(shift(start, i), i);
  }

  function include({history, firstDay, lastDay}) {
    if (lastDay < start) return;
    let connected = false;
    let guest = false;
    for (const entry of history) {
      if (entry.day < start || entry.day > day) continue;
      connected ||= !!entry.connected;
      guest ||= entry.guest;
      totals.sessions += entry.sessions;
      if (hourly) {
        for (let i = 0; i < length; i++) {
          const bit = 1 << i;
          if (entry.connected & bit) trend.signedIn[i]++;
          else if (entry.hours & bit) trend.signedOut[i]++;
        }
      } else {
        const index = indices.get(entry.day);
        if (entry.connected) trend.signedIn[index]++;
        else trend.signedOut[index]++;
      }
    }
    totals.visitors++;
    if (connected) totals.signedIn++;
    if (guest) totals.guests++;
    if (firstDay >= start) totals.newUsers++;
  }
  return {days, start, include, totals};
}

// One private, bounded document per installation. Each bit marks an hour of
// activity. No profile, Firebase UID or client-supplied time is stored.
function createAppAudience({firestore, clock = Date.now}) {
  const records = firestore.collection("appAudience");
  async function record(data, context) {
    if (
      typeof data?.id !== "string" ||
      !installation.test(data.id) ||
      typeof data.guest !== "boolean" ||
      Object.keys(data).length !== 2
    ) {
      throw new HttpsError("invalid-argument", "Visite invalide.");
    }
    const provider = context.auth?.token?.firebase?.sign_in_provider;
    const signedIn = !!context.auth?.uid && !!provider && provider !== "anonymous";
    const key = createHash("sha256")
      .update("app-audience:" + data.id)
      .digest("hex");
    const ref = records.doc(key);
    await firestore.runTransaction(async (tx) => {
      const previous = (await tx.get(ref)).data();
      const now = Math.max(clock(), previous?.lastSeen || 0);
      const {day, hour} = localTime(now);
      const cutoff = shift(day, -89);
      const history = (previous?.history || []).filter((entry) => entry.day >= cutoff);
      let current = history.at(-1);
      if (current?.day !== day) {
        current = {day, hours: 0, connected: 0, guest: false, sessions: 0};
        history.push(current);
      }
      const bit = 1 << hour;
      const guest = data.guest && !signedIn;
      if (
        now - previous?.lastSeen < 60000 &&
        current.hours & bit &&
        (!signedIn || current.connected & bit) &&
        (!guest || current.guest)
      )
        return;
      if (!previous || now - previous.lastSeen >= halfHour) current.sessions++;
      current.hours |= bit;
      if (signedIn) current.connected |= bit;
      if (guest) current.guest = true;
      tx.set(ref, {
        firstDay: previous?.firstDay || day,
        lastDay: day,
        lastSeen: now,
        history,
        expiresAt: new Date(now + 90 * 86400000),
      });
    });
    return {ok: true};
  }

  async function read(data, context) {
    const token = context.auth?.token;
    if (
      !context.auth?.uid ||
      !(
        token?.admin === true ||
        (token?.email_verified === true && token.email?.toLowerCase() === "sanonmaeva064@gmail.com")
      )
    ) {
      throw new HttpsError("permission-denied", "Accès administrateur requis.");
    }
    if (
      !data ||
      Object.keys(data).length !== 1 ||
      (data.recent !== true && !periods.includes(data.days))
    ) {
      throw new HttpsError("invalid-argument", "Période invalide.");
    }
    const now = clock();
    if (data.recent) {
      const count = await records
        .where("lastSeen", ">=", now - halfHour)
        .count()
        .get();
      return {active: count.data().count};
    }

    const today = localTime(now);
    const first = await records.orderBy("firstDay").limit(1).select("firstDay").get();
    const since = first.docs[0]?.get("firstDay");
    if (!since) return {visitors: null};
    // The same rows cover every shorter dashboard tab. Keep the requested
    // report at the top level for clients that only understand one period.
    const reports = periods.filter(days => days <= data.days)
      .map(days => audiencePeriod(days, since, today));
    const primary = reports.at(-1);
    const entries = records.where("lastDay", ">=", primary.start).select("history", "firstDay", "lastDay");
    for await (const doc of entries.stream()) {
      const row = doc.data();
      for (const report of reports) report.include(row);
    }
    if (reports.length === 1) return primary.totals;
    const shorter = Object.fromEntries(reports.slice(0, -1).map(r => [r.days, r.totals]));
    return {...primary.totals, shorter};
  }
  return {record, read};
}

module.exports = {createAppAudience};
