import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';

const text = await readFile(new URL('../entry/src/main/ets/model/SceneEngine.ets', import.meta.url), 'utf8');
const { SceneEngine, initialScene, restoreScene } = await import(
  'data:text/javascript;base64,' + Buffer.from(stripTypeScriptTypes(text)).toString('base64')
);
const engine = new SceneEngine();
const time = 1000;

test('正常：高温、干燥及低光同时联动三台设备', () => {
  const initial = initialScene();
  const next = engine.evaluate(initial, [34, 39, 2800], time);
  assert.deepEqual(next.devices, [true, true, true]);
  assert.deepEqual(initial.devices, [false, false, false]);
  assert.equal(next.logs.length, 3);
  assert.match(next.logs[0].detail, /实测 2800 lx/);
});

test('边界：29 °C 不触发，30 °C 触发，重复评估记录状态已达', () => {
  const below = engine.evaluate(initialScene(), [29, 62, 8500], time);
  assert.equal(below.devices[0], false);
  const equal = engine.evaluate(below, [30, 62, 8500], time);
  assert.equal(equal.devices[0], true);
  assert.match(engine.evaluate(equal, equal.environment, time).logs[0].title, /状态已达/);
});

test('冲突：优先级靠前的规则生效，停用后下一条规则接管', () => {
  const scene = engine.saveRule(initialScene(), {
    id: 0, name: '关闭风扇', sensor: 0, atLeast: true, threshold: 30, device: 0, turnOn: false, enabled: true
  });
  const high = engine.evaluate(scene, [34, 62, 8500], time);
  assert.equal(high.devices[0], true);
  assert.match(high.logs[0].detail, /已由「高温排风」处理/);
  const changed = engine.saveRule(high, { ...high.rules[0], enabled: false });
  assert.equal(engine.evaluate(changed, high.environment, time).devices[0], false);
});

test('异常：拒绝非法阈值、设备和环境快照，原数据不变', () => {
  const scene = initialScene();
  assert.throws(() => engine.saveRule(scene, { ...scene.rules[0], threshold: 51 }), /整数阈值/);
  assert.throws(() => engine.evaluate(scene, [26, -1, 8500], time), /读数超出范围/);
  assert.throws(() => engine.control(scene, -1, true, time), /无效设备操作/);
  assert.equal(scene.rules[0].threshold, 30);
});

test('编辑与删除：保留原优先级与 ID，删除后规则移出', () => {
  const scene = initialScene();
  const edited = engine.saveRule(scene, { ...scene.rules[0], name: '高温通风', threshold: 33 });
  assert.equal(edited.rules[0].name, '高温通风');
  assert.equal(edited.rules[0].id, scene.rules[0].id);
  assert.equal(engine.deleteRule(edited, edited.rules[0].id).rules.length, 2);
});

test('存档：回读完整状态，拒绝损坏数据，操作记录最多保留二十条', () => {
  let scene = engine.evaluate(initialScene(), [34, 39, 2800], time);
  for (let i = 0; i < 25; i++) {
    scene = engine.control(scene, 0, i % 2 === 0, time + i);
  }
  assert.equal(scene.logs.length, 20);
  assert.deepEqual(restoreScene(JSON.stringify(scene)), scene);
  assert.throws(() => restoreScene('{"version":99}'), /存档格式无效/);
  assert.throws(() => restoreScene(JSON.stringify({ ...scene, devices: [true, 1, true] })), /存档格式无效/);
});
