const {test} = require("node:test");
const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const {join} = require("node:path");
const {mediaType} = require("../community_media");

test("accepts bounded JPEG images, refuses renamed, truncated and oversized files", () => {
  const image = readFileSync(join(__dirname, "../../../assets/images/bg_bingo_-_Moyenne.jpeg"));
  assert.equal(mediaType(image, "image/jpeg"), "image");
  for (const invalid of [Buffer.alloc(0), image.subarray(0, 30), Buffer.from("Not an image"),
    Buffer.concat([image, Buffer.alloc(600001)])]) {
    assert.equal(mediaType(invalid, "image/jpeg"), null);
  }
  assert.equal(mediaType(image, "audio/wav"), null);
  assert.equal(mediaType(image, "image/svg+xml"), null);
});
