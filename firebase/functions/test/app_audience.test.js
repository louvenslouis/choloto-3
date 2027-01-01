const {test} = require("node:test");
const assert = require("node:assert/strict");
const {createAppAudience} = require("../app_audience");

const admin = {auth: {uid: "admin", token: {admin: true}}};
const now = Date.parse("2026-03-10T02:15:00-04:00");

function fixture(rows) {
  const reads = {first: 0, scans: 0, rows: 0};
  const records = {
    orderBy: () => ({
      limit: () => ({select: () => ({get() {
        reads.first++;
        return {docs: rows.length ? [{get: () => rows[0].firstDay}] : []};
      }})}),
    }),
    where(field, op, start) {
      assert.deepEqual([field, op], ["lastDay", ">="]);
      return {select: (...fields) => ({
        async *stream() {
          reads.scans++;
          for (const row of rows) {
            if (row.lastDay < start) continue;
            reads.rows++;
            yield {data: () => Object.fromEntries(fields.map(key => [key, row[key]]))};
          }
        },
      })};
    },
  };
  const {read} = createAppAudience({firestore: {collection: () => records}, clock: () => now});
  return {read, reads};
}

test("one stream supplies every shorter audience period, including inactive weeks and hourly sign-ins", async () => {
  const rows = [
    {firstDay: "2025-12-01", lastDay: "2026-01-01", history: [
      {day: "2026-01-01", hours: 1, connected: 1, guest: false, sessions: 1},
    ]},
    {firstDay: "2026-02-20", lastDay: "2026-03-10", history: [
      {day: "2026-02-20", hours: 1, connected: 1, guest: true, sessions: 1},
      {day: "2026-03-10", hours: 2, connected: 0, guest: false, sessions: 1},
    ]},
    {firstDay: "2026-03-04", lastDay: "2026-03-04", history: [
      {day: "2026-03-04", hours: 1, connected: 1, guest: false, sessions: 1},
    ]},
    {firstDay: "2026-03-10", lastDay: "2026-03-10", history: [
      {day: "2026-03-10", hours: 7, connected: 6, guest: true, sessions: 2},
    ]},
  ];
  const {read, reads} = fixture(rows);
  for (const viewer of [{}, {auth: {uid: "member", token: {}}}]) {
    await assert.rejects(read({days: 90}, viewer), {code: "permission-denied"});
  }
  const report = await read({days: 90}, admin);
  assert.deepEqual(reads, {first: 1, scans: 1, rows: 4});
  assert.equal(report.sessions, 6);
  assert.deepEqual(Object.keys(report.shorter), ["1", "7", "30"]);
  assert.deepEqual(report.shorter[1], {
    visitors: 2, signedIn: 1, guests: 1, newUsers: 1, sessions: 3,
    trend: {start: "2026-03-10", signedIn: [0, 1, 1], signedOut: [1, 1, 0]},
  });
  assert.equal(report.shorter[7].visitors, 3);
  assert.equal(report.shorter[7].signedIn, 2);
  assert.equal(report.shorter[7].trend.signedIn[0], 1);
  assert.equal(report.shorter[30].signedIn, 3);
  for (const days of [1, 7, 30]) {
    const {shorter, ...primary} = await read({days}, admin);
    assert.deepEqual(report.shorter[days], primary);
    if (days === 1) assert.equal(shorter, undefined);
    else assert.deepEqual(shorter[1], report.shorter[1]);
  }
});

test("no audience or a recent first visit preserves the historical report boundaries", async () => {
  assert.deepEqual(await fixture([]).read({days: 30}, admin), {visitors: null});
  const {read} = fixture([{firstDay: "2026-03-09", lastDay: "2026-03-09",
    history: [{day: "2026-03-09", hours: 1, connected: 0, guest: false, sessions: 1}]}]);
  const report = await read({days: 30}, admin);
  assert.deepEqual(report.trend.signedOut, [1, 0]);
  assert.deepEqual(report.shorter[7].trend, report.trend);
  assert.equal(report.shorter[1].visitors, 0);
});
