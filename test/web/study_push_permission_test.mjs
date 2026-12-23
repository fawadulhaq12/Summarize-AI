import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../../web/study-push.js', import.meta.url), 'utf8');

function browser(initial, secure = true) {
  let prompts = 0;
  let registrations = 0;
  const navigator = {serviceWorker: {register() { registrations++; }}};
  const notification = {
    permission: initial,
    async requestPermission() { prompts++; return this.permission = 'granted'; },
  };
  const window = {isSecureContext: secure, Notification: notification, PushManager: {}, caches: {}};
  vm.runInNewContext(source, {window, Notification: notification, navigator, document: {baseURI: 'http://localhost:7357/'}, URL});
  return {window, prompts: () => prompts, registrations: () => registrations};
}

test('blocked and unsupported environments do not request permission or register', async () => {
  for (const [state, secure, expected] of [['denied', true, 'denied'], ['default', false, 'unsupported']]) {
    const runtime = browser(state, secure);
    assert.equal(await runtime.window.requestStudyPushPermission(), expected);
    await assert.rejects(runtime.window.enableStudyPush(Promise.resolve('key'), 'owner', 'api'));
    assert.equal(runtime.prompts(), 0);
    assert.equal(runtime.registrations(), 0);
  }
});

test('permission is requested by the explicit action and reused once granted', async () => {
  const runtime = browser('default');
  assert.equal(runtime.window.studyPushPermission(), 'default');
  await assert.rejects(runtime.window.enableStudyPush(Promise.resolve('key'), 'owner', 'api'));
  assert.equal(runtime.prompts(), 0);
  assert.equal(await runtime.window.requestStudyPushPermission(), 'granted');
  assert.equal(await runtime.window.requestStudyPushPermission(), 'granted');
  assert.equal(runtime.prompts(), 1);
});
