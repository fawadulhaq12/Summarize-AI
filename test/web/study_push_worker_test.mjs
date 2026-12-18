import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const source = readFileSync(new URL('../../web/study-push/worker.js', import.meta.url), 'utf8');

function setup(allowed = true) {
  const handlers = new Map();
  const notifications = [];
  const requests = [];
  const opened = [];
  const deliveries = [];
  const binding = {owner: 'owner', revision: 'revision', api: 'http://127.0.0.1:8000/api/v1'};
  const self = {
    registration: {
      scope: 'http://127.0.0.1:7357/study-push/',
      async showNotification(title, options) { notifications.push({title, ...options}); },
    },
    addEventListener(name, handle) { handlers.set(name, handle); },
    clients: {async openWindow(url) { opened.push(url); }},
  };
  runInNewContext(source, {
    self, URL, Response, AbortSignal, Notification: {maxActions: 2},
    caches: {async open() { return {async match() { return {async json() { return binding; }}; }, async put() {}}; }},
    async fetch(url, options) {
      if (url.includes('/reminder-delivery')) {
        requests.push({url, options});
        return {ok: true, async json() { return {allowed, title: 'Attend class', at: new Date().toISOString()}; }};
      }
      if (/\/delivery(?:-result)?(?:\?|$)/.test(url)) {
        deliveries.push({url, options});
        return {ok: true, async json() { return {allowed}; }};
      }
      requests.push({url, options});
      return {ok: true, async json() { return {accepted: 2, correct: 1, explanation: 'Source explanation'}; }};
    },
  });
  function emit(name, fields) {
    return new Promise((resolve, reject) => handlers.get(name)({
      ...fields, waitUntil(pending) { pending.then(resolve, reject); },
    }));
  }
  const data = {
    ...binding, plan: 'plan', session: 'session', title: 'Notes',
    at: new Date(Date.now() - 1000).toISOString(),
    expires: new Date(Date.now() + 60000).toISOString(), deliveryGrant: 'delivery-grant',
  };
  return {
    data, notifications, requests, opened, deliveries,
    push: data => emit('push', {data: {json: () => data}}),
    click: (data, action) => emit('notificationclick', {action, notification: {data, close() {}}}),
  };
}

test('task notifications show real title, authorize delivery and complete separately from study', async () => {
  const worker = setup();
  const task = {...worker.data, mode:'task', task:'task-1', grant:'task-grant', deliverUntil:worker.data.expires};
  await worker.push(task);
  assert.match(worker.notifications[0].body, /Attend class/);
  assert.equal(worker.notifications[0].tag, 'task-task-1');
  await worker.click(task, 'complete-task');
  assert.match(worker.requests[1].url, /tasks\/task-1\/reminder-complete/);
  assert.equal(worker.requests[1].options.headers['X-Task-Reminder-Grant'], 'task-grant');
  assert.equal(worker.deliveries.length, 0);
  await worker.click(task, 'open');
  assert.match(worker.opened[0], /tasks\?taskId=task-1/);
  const denied = setup(false);
  await denied.push(task);
  assert.equal(denied.notifications.length, 0);
});

test('a denied logical delivery never presents a system notification', async () => {
  const worker = setup(false);
  await worker.push({...worker.data, mode: 'keyPoints', items: [{point: 'Source point'}]});
  assert.equal(worker.notifications.length, 0);
  assert.equal(worker.deliveries.length, 1);
});

test('reveals and advances assigned cards with a single quiet notification tag', async () => {
  const worker = setup();
  const data = {...worker.data, mode: 'flashcards', grant: 'scoped-grant',
    items: [{id: 'one', front: 'First?', back: 'First answer'}, {id: 'two', front: 'Second?', back: 'Second answer'}]};
  await worker.push(data);
  assert.equal(worker.deliveries.length, 2);
  assert.equal(worker.notifications[0].body, 'First?');
  await worker.click(data, 'reveal');
  assert.equal(worker.notifications[1].body, 'First answer');
  assert.equal(worker.notifications[1].tag, worker.notifications[0].tag);
  assert.equal(worker.notifications[1].silent, true);
  await worker.click(worker.notifications[1].data, 'next');
  assert.equal(worker.notifications[2].body, 'Second?');
  await worker.click(worker.notifications[2].data, 'reveal');
  await worker.click(worker.notifications[3].data, 'review');
  assert.deepEqual(JSON.parse(worker.requests[0].options.body), {reviewed: ['one', 'two']});
});

test('stale owners and expired pushes are ignored, while Quiz opens the assigned session', async () => {
  const worker = setup();
  const data = {...worker.data, mode: 'quiz',
    items: [{question: 'Question?', options: ['One', 'Two', 'Three', 'Four']}]};
  await worker.push({...data, owner: 'other'});
  await worker.push({...data, expires: worker.data.at});
  await worker.push({...data, deliverUntil: worker.data.at});
  assert.equal(worker.notifications.length, 0);
  await worker.push(data);
  assert.match(worker.notifications[0].body, /D\. Four/);
  await worker.click(data, 'open');
  assert.deepEqual(worker.opened, ['http://127.0.0.1:7357/#/study-plans/plan/sessions/session']);
});

test('selecting a group writes no answer and feedback uses the server result', async () => {
  const worker = setup();
  const quiz = {...worker.data, mode: 'quiz', directQuiz: true, grant: 'session-grant',
    items: [{id: 'mcq', question: 'Question?', options: ['One', 'Two', 'Three', 'Four']}]};
  await worker.push(quiz);
  assert.deepEqual(Array.from(worker.notifications[0].actions, item => item.action), ['group-0', 'group-2']);
  await worker.click(quiz, 'group-2');
  assert.equal(worker.requests.length, 0);
  const grouped = worker.notifications[1].data;
  await worker.click(grouped, 'answer-1');
  assert.equal(worker.requests.length, 0);
  await worker.click(grouped, 'answer-2');
  assert.match(worker.requests[0].url, /study-push\/answer/);
  assert.deepEqual(JSON.parse(worker.requests[0].options.body), {item: 'mcq', answer: 2});
  assert.match(worker.notifications[2].body, /^Incorrect\. Answer B\. Source explanation/);
  assert.equal(worker.notifications[2].tag, worker.notifications[0].tag);
});

test('test Quiz feedback never writes progress and partial previews never offer completion', async () => {
  const worker = setup();
  const data = {...worker.data, test: true, mode: 'quiz', directQuiz: true, group: 0,
    items: [{id: 'mcq', question: 'Question?', options: ['One', 'Two', 'Three', 'Four'],
      demoFeedback: {correct: 1, explanation: 'Source explanation'}}]};
  await worker.click(data, 'answer-1');
  assert.equal(worker.requests.length, 0);
  assert.match(worker.notifications[0].body, /^Correct/);
  await worker.push({...worker.data, mode: 'keyPoints', test: true, completePreview: false,
    items: [{point: 'First point'}]});
  assert.deepEqual(Array.from(worker.notifications[1].actions, item => item.action), ['open']);
});
