// Run after the Godot model and editor tests. Use the actual v1 reader without a browser.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const read = path => fs.readFileSync(path,'utf8');
const editor = read('editor.js');
const validation = editor.slice(editor.indexOf('function parseMap('),editor.indexOf("$('#open').onclick"));
const labels = editor.match(/const labelOptions = [^;]*;/)[0];
const parse = vm.runInNewContext([read('world.js'),labels,validation,'parseMap'].join('\n'));
const original = parse(read('godot/elden.quill'));
const restored = parse(read('.build/roundtrip.quill'));
// Godot and JS may parse the last decimal place differently. Keep integers exact.
let maxError = 0;
function compare(a,b) {
  if (typeof a === 'number' && !Number.isInteger(a)) {
    maxError = Math.max(maxError, Math.abs(a-b));
    assert.ok(Math.abs(a-b) < 1e-8);
  } else if (a && typeof a === 'object') {
    assert.equal(Array.isArray(a),Array.isArray(b));
    assert.deepEqual(Object.keys(a).sort(),Object.keys(b).sort());
    for (const key of Object.keys(a)) compare(a[key],b[key]);
  } else {
    assert.equal(a,b);
  }
}
const withoutIds = entries => entries.map(({object_id,...rest})=>rest);
const restoredIds = [...restored.terrain,...restored.items].map(item=>item.object_id);
assert.ok(restoredIds.every(uid=>/^[0-9a-f]{32}$/.test(uid)));
assert.equal(new Set(restoredIds).size,restoredIds.length);
compare(original,{...restored,terrain:withoutIds(restored.terrain),items:withoutIds(restored.items)});
console.log('Largest numeric round-trip difference',maxError);
const changed = parse(read('.build/editor-draft.quill'));
assert.ok(changed.items.some(item=>item.id===14));
assert.ok(changed.terrain.length > 0);
const range = parse(read('.build/stormspine.quill'));
assert.ok([4,6,8].every(id => range.items.some(item => item.id === id)));
assert.ok(range.items.some(item => item.style === 'trail'));
assert.ok(range.items.some(item => item.layer === 'rivers'));
const variation = parse(read('.build/variation.quill'));
const trees = item => [8,9,10,11].includes(item.id);
const fixed = map => map.items.filter(item => !trees(item));
compare(withoutIds(fixed(range)),withoutIds(fixed(variation)));
assert.notDeepEqual(withoutIds(range.items.filter(trees)),withoutIds(variation.items.filter(trees)));
for (const map of [range,variation]) {
  const group = Object.values(map.generation_groups)[0];
  assert.equal(group.kind,'range');
  assert.deepEqual(Object.keys(group.members).sort(), Array.from(map.items,item => item.object_id).sort());
}
assert.equal(Object.values(variation.generation_groups)[0].variations[0].scope,'forests');
const generated = parse(read('.build/generation.quill'));
const groups = Object.values(generated.generation_groups);
assert.equal(groups.length,2);
assert.equal(Object.keys(groups.find(g=>g.kind==='range').edited).length,1);
assert.ok(groups.find(g=>g.kind==='forest').stroke.length>2);
console.log('PASS: v1 reader accepted the sample, draft, range and forest variation. All non-tree items match.');
const regenerated = parse(read('.build/regenerated.quill'));
const terrain = Object.values(regenerated.generation_groups)[0];
assert.equal(Object.keys(terrain.edited).length,3);
assert.equal(Object.keys(terrain.pins).length,5);
assert.ok(Object.values(terrain.pins).some(pin=>pin.source));
assert.ok(Object.values(terrain.pins).some(pin=>pin.outlet));
const linked = parse(read('examples/Stormspine-linked.quill'));
compare(fixed(regenerated),fixed(linked));
console.log('PASS: v1 reader retained pins, edits and all non-tree geometry after regeneration.');
const controlled = parse(read('.build/terrain-controls.quill'));
const settings = Object.values(controlled.generation_groups)[0];
assert.notDeepEqual(settings.spine,settings.stroke);
assert.equal(settings.mask.length,2);
assert.ok(settings.mask[1].erase);
assert.equal(settings.clearance.shore,6);
assert.equal(settings.clearance.routes,4);
console.log('PASS: v1 reader retained the edited spine, mask strokes and obstacle settings.');
const multi = parse(read('.build/multi.quill'));
assert.equal(multi.items[5].edit_group,multi.items[8].edit_group);
assert.equal(multi.items[5].stamp_angle,-15);
assert.equal(multi.items[5].stamp_flip,true);
console.log('PASS: v1 reader accepted grouped items and kept the optional stamp transforms.');
const depth = parse(read('.build/depth.quill'));
assert.equal(depth.items[0].stamp_anchor,'base');
assert.equal(depth.items[1].stamp_depth,'front');
assert.ok(depth.layer_stack.find(row=>row.key==='symbols').auto_depth);
compare(depth.items,JSON.parse(read('.build/depth.quill')).items);
console.log('PASS: v1 reader kept symbol centers, base anchors, depth overrides and layer sorting.');
const layered = parse(read('.build/custom-layers.quill'));
assert.equal(layered.items[0].paint_layer,layered.items[2].paint_layer);
assert.ok(layered.layer_stack.some(row => row.key === layered.items[0].paint_layer && row.title === 'Trade routes'));
assert.ok(layered.layer_stack.some(row => row.key === 'rivers' && row.opacity === 50 && row.locked));
console.log('PASS: v1 reader retained custom layer references and settings.');
