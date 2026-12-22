import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const source = readFileSync(new URL('../../web/study-push/worker.js', import.meta.url), 'utf8');

function setup(allowed = true, maxActions = 2, answerResult = null) {
  const handlers = new Map();
  const notifications = [];
  const requests = [];
  const opened = [];
  const deliveries = [];
  const messages = [];
  const binding = {owner: 'owner', revision: 'revision', api: 'http://127.0.0.1:8000/api/v1'};
  const self = {
    registration: {
      scope: 'http://127.0.0.1:7357/study-push/',
      async showNotification(title, options) { notifications.push({title, ...options}); },
    },
    addEventListener(name, handle) { handlers.set(name, handle); },
    clients: {
      async openWindow(url) { opened.push(url); },
      async matchAll() { return [{postMessage(message) { messages.push(JSON.parse(JSON.stringify(message))); }}]; },
    },
  };
  runInNewContext(source, {
    self, URL, Response, AbortSignal, Notification: {maxActions},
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
      return {ok: true, async json() {
        return answerResult ?? {accepted: 2, correct: 1, explanation: 'Source explanation'};
      }};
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
    data, notifications, requests, opened, deliveries, messages,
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
  assert.match(worker.opened[0], /#\/task-details\/task-1$/);
  const denied = setup(false);
  await denied.push(task);
  assert.equal(denied.notifications.length, 0);
});

test('opening a presented task records the interaction without completing it', async () => {
  const worker = setup();
  const task = {...worker.data, mode:'task', task:'task-read', grant:'task-grant',
    receipt:'task-receipt', deliverUntil:worker.data.expires};
  await worker.push(task);
  await worker.click(task, 'open');
  assert.ok(worker.requests.some(request =>
    request.url.endsWith('/receipt/task-receipt') &&
    JSON.parse(request.options.body).state === 'interacted'));
  assert.ok(!worker.requests.some(request => request.url.includes('/reminder-complete')));
  assert.match(worker.opened[0], /#\/task-details\/task-read$/);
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
  assert.deepEqual(worker.messages, [{type: 'studyQuizProgress', owner: 'owner'}]);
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
  assert.deepEqual(worker.opened, ['http://127.0.0.1:7357/#/study-plans/plan/sessions/session?notification=1']);
});

test('four supported actions submit directly and feedback uses the server result', async () => {
  const worker = setup(true, 4);
  const quiz = {...worker.data, mode: 'quiz', directQuiz: true, grant: 'session-grant',
    items: [{id: 'mcq', question: 'Question?', options: ['One', 'Two', 'Three', 'Four']}]};
  await worker.push(quiz);
  assert.deepEqual(Array.from(worker.notifications[0].actions, item => item.action), ['answer-0', 'answer-1', 'answer-2', 'answer-3']);
  await worker.click(quiz, 'answer-2');
  assert.match(worker.requests[0].url, /study-push\/answer/);
  assert.deepEqual(JSON.parse(worker.requests[0].options.body), {item: 'mcq', answer: 2});
  assert.match(worker.notifications[1].body, /^Incorrect\. Answer B\. Two\.\nSource explanation/);
  assert.deepEqual(worker.messages, [{type: 'studyQuizProgress', owner: 'owner'}]);
  assert.equal(worker.notifications[1].tag, worker.notifications[0].tag);
  const limited = setup(true, 2);
  await limited.push({...quiz, ...limited.data});
  assert.deepEqual(Array.from(limited.notifications[0].actions, item => item.action), ['open']);
  await limited.click(limited.notifications[0].data, 'open');
  assert.equal(limited.requests.length, 0);
  assert.match(limited.opened[0], /notification=1&question=mcq$/);
});

test('the next unanswered question is fetched from the accepted server response', async () => {
  const next = {id: 'next', question: 'Next question?', options: ['Alpha', 'Beta', 'Gamma', 'Delta']};
  const worker = setup(true, 4, {accepted: 0, correct: 0, explanation: 'Source explanation',
    score: 1, out_of: 3, completed: false, next});
  const quiz = {...worker.data, mode: 'quiz', directQuiz: true, grant: 'session-grant',
    items: [{id: 'first', question: 'First question?', options: ['One', 'Two', 'Three', 'Four']}]};
  await worker.push(quiz);
  await worker.click(quiz, 'answer-0');
  assert.match(worker.notifications[1].body, /Score: 1\/3/);
  await worker.click(worker.notifications[1].data, 'next-quiz');
  assert.match(worker.notifications[2].body, /D\. Delta/);
  assert.equal(worker.notifications[2].data.items[0].id, 'next');
  assert.deepEqual(Array.from(worker.notifications[2].actions, item => item.action),
    ['answer-0', 'answer-1', 'answer-2', 'answer-3']);
});

test('test Quiz feedback never writes progress and partial previews never offer completion', async () => {
  const worker = setup(true, 4);
  const data = {...worker.data, test: true, mode: 'quiz', directQuiz: true,
    items: [{id: 'mcq', question: 'Question?', options: ['One', 'Two', 'Three', 'Four'],
      demoFeedback: {correct: 1, explanation: 'Source explanation'}}]};
  await worker.click(data, 'answer-1');
  assert.equal(worker.requests.length, 0);
  assert.match(worker.notifications[0].body, /^Correct/);
  await worker.push({...worker.data, mode: 'keyPoints', test: true, completePreview: false,
    items: [{point: 'First point'}]});
  assert.deepEqual(Array.from(worker.notifications[1].actions, item => item.action), ['open']);
});
