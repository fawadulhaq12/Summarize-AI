const cacheName = 'recall-study-push';
const bindingUrl = new URL('binding', self.registration.scope);
const appUrl = new URL('../', self.registration.scope);
const labels = {quiz: 'Quiz', flashcards: 'Flashcards', summary: 'Summary', keyPoints: 'Key Points'};
const pendingActions = new Set();

self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));

async function bindingFor(data) {
  const cache = await caches.open(cacheName);
  const binding = await (await cache.match(bindingUrl))?.json();
  if (binding?.owner !== data.owner || binding?.revision !== data.revision) return null;
  return binding;
}

const expired = data => !data.test && Date.now() >= Date.parse(data.expires);
const choice = index => String.fromCharCode(65 + index);

async function announceProgress(owner) {
  try {
    const tabs = await self.clients.matchAll({type: 'window', includeUncontrolled: true});
    for (const tab of tabs) tab.postMessage({type: 'studyQuizProgress', owner});
  } catch (_) { /* The persisted change will also appear on refresh. */ }
}

async function receipt(data, binding, state) {
  if (!data.receipt || !binding) return;
  try {
    await fetch(`${binding.api}/study-push/receipt/${data.receipt}`, {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({state}), signal: AbortSignal.timeout(4000),
    });
  } catch (_) {
    // A diagnostic network failure must never stop presentation or progress.
  }
}

async function deliveryRequest(data, binding, suffix) {
  const grant = data.deliveryGrant;
  if (!grant || !binding) return false;
  try {
    const response = await fetch(`${binding.api}/study-plans/${data.plan}/sessions/${data.session}/${suffix}`, {
      method: 'POST', headers: {'X-Study-Progress-Grant': grant}, signal: AbortSignal.timeout(4000),
    });
    return response.ok && (suffix !== 'delivery' || (await response.json()).allowed === true);
  } catch (_) { return false; }
}

async function show(data) {
  if (!await bindingFor(data) || expired(data)) return false;
  if (!data.test && !data.updated && Date.now() >= Date.parse(data.deliverUntil)) return false;
  const index = data.index || 0;
  const item = data.items[index];
  if (!item) return false;
  let body;
  const actions = [];
  if (data.mode === 'flashcards') {
    body = data.revealed ? item.back : item.front;
    if (!data.revealed) actions.push({action: 'reveal', title: 'Reveal Answer'});
    else if (index + 1 < data.items.length) actions.push({action: 'next', title: 'Next Card'});
    else if (data.grant || (data.test && data.completePreview)) actions.push({action: 'review', title: 'Mark Reviewed'});
  } else if (data.mode === 'quiz') {
    body = [item.question, ...item.options.map((option, i) => `${choice(i)}. ${option}`)].join('\n');
    if (data.feedback) {
      const result = data.feedback.accepted === data.feedback.correct ? 'Correct' : 'Incorrect';
      const score = data.feedback.out_of == null ? '' : ` Score: ${data.feedback.score}/${data.feedback.out_of}.`;
      const correctOption = item.options[data.feedback.correct];
      body = `${result}. Answer ${choice(data.feedback.correct)}. ${correctOption}.${score}\n${data.feedback.explanation}`;
      if (!data.feedback.completed && (data.feedback.next || (data.test && index + 1 < data.items.length))) {
        actions.push({action: 'next-quiz', title: 'Next Question'});
      }
    } else if (data.directQuiz && (data.grant || item.demoFeedback) && (Notification.maxActions ?? 0) >= 4) {
      for (let answer = 0; answer < 4; answer++) {
        actions.push({action: `answer-${answer}`, title: choice(answer)});
      }
    }
  } else if (data.mode === 'summary') {
    body = item.paragraphs[0];
    if (data.grant || (data.test && data.completePreview)) actions.push({action: 'review', title: 'Mark as Read'});
  } else {
    body = data.items.map(point => `• ${point.point}`).join('\n');
    if (data.grant || (data.test && data.completePreview)) actions.push({action: 'review', title: 'Mark Reviewed'});
  }
  actions.push({action: 'open', title: data.mode === 'quiz' ? 'Open Quiz' : 'Open Session'});
  await self.registration.showNotification(`${data.test ? 'Test · ' : ''}${labels[data.mode]} · ${data.title}`, {
    body, data, actions: actions.slice(0, Notification.maxActions ?? 2),
    tag: `study-${data.test ? 'test-' : ''}${data.session}-${data.at}`,
    icon: new URL('icons/Icon-192.png', appUrl).href,
    renotify: false,
    silent: Boolean(data.updated),
  });
  return true;
}

async function receive(data) {
  const binding = await bindingFor(data);
  if (!binding) return;
  if (data.mode === 'task') {
    if (expired(data) || Date.now() >= Date.parse(data.deliverUntil)) return;
    try {
      const response = await fetch(`${binding.api}/tasks/${data.task}/reminder-delivery`, {
        method: 'POST', headers: {'X-Task-Reminder-Grant': data.grant}, signal: AbortSignal.timeout(4000),
      });
      if (!response.ok) return;
      const task = await response.json();
      if (!task.allowed || !await bindingFor(data)) return;
      await self.registration.showNotification('Task reminder', {
        body: `${task.title}\n${new Date(task.at).toLocaleTimeString([], {hour: 'numeric', minute: '2-digit'})}`,
        data, tag: `task-${data.task}`, renotify: false,
        icon: new URL('icons/Icon-192.png', appUrl).href,
        actions: [{action:'complete-task', title:'Mark Complete'},{action:'open', title:'Open Task'}].slice(0, Notification.maxActions ?? 2),
      });
      await receipt(data, binding, 'presented');
    } catch (_) { await receipt(data, binding, 'failed'); }
    return;
  }
  const received = receipt(data, binding, 'received');
  if (!data.test && (expired(data) || Date.now() >= Date.parse(data.deliverUntil) ||
      !await deliveryRequest(data, binding, 'delivery'))) {
    await received;
    await receipt(data, binding, 'discarded');
    return;
  }
  let displayed;
  try {
    displayed = await show(data);
  } catch (error) {
    await received;
    await receipt(data, binding, 'failed');
    if (!data.test) await deliveryRequest(data, binding, 'delivery-result?presented=false');
    throw error;
  }
  await received;
  await receipt(data, binding, displayed ? 'presented' : 'discarded');
  if (!data.test) await deliveryRequest(data, binding, `delivery-result?presented=${displayed}`);
  if (displayed) {
    const cache = await caches.open(cacheName);
    await cache.put(new URL('last-chrome-receipt', self.registration.scope), new Response(
      JSON.stringify({mode: data.mode, test: data.test, registeredAt: new Date().toISOString()}),
    ));
  }
}

self.addEventListener('push', event => event.waitUntil(receive(event.data.json())));

async function interact(notification, action) {
  const data = notification.data;
  const binding = await bindingFor(data);
  if (!binding || expired(data)) {
    notification.close();
    return;
  }
  const interaction = receipt(data, binding, 'interacted');
  if (data.mode === 'task') await interaction;
  try {
    await handleAction(notification, action, data, binding);
  } finally {
    await interaction;
  }
}

async function handleAction(notification, action, data, binding) {
  if (data.mode === 'task') {
    if (action === 'complete-task') {
      try {
        const response = await fetch(`${binding.api}/tasks/${data.task}/reminder-complete`, {method:'POST',
          headers:{'X-Task-Reminder-Grant': data.grant}, signal: AbortSignal.timeout(8000)});
        if (response.ok) { notification.close(); return; }
      } catch (_) { /* Open the task so the user can retry. */ }
    }
    notification.close();
    await self.clients.openWindow(new URL(`#/task-details/${encodeURIComponent(data.task)}`, appUrl).href);
    return;
  }
  if (data.mode === 'quiz' && data.directQuiz) {
    if (action === 'next-quiz' && data.feedback) {
      const next = data.feedback.next;
      await show({...data, updated: true, feedback: null,
        items: next ? [next] : data.items, index: next ? 0 : (data.index || 0) + 1});
      return;
    }
    if (/^answer-[0-3]$/.test(action) && !data.feedback) {
      const item = data.items[data.index || 0];
      const answer = Number(action.at(-1));
      if ((Notification.maxActions ?? 0) < 4 || item.options.length !== 4) return;
      try {
        let feedback;
        if (data.test) {
          feedback = {...item.demoFeedback, accepted: answer};
        } else {
          const response = await fetch(`${binding.api}/study-push/answer/${data.plan}/${data.session}`, {
            method: 'PUT',
            headers: {'Content-Type': 'application/json', 'X-Study-Progress-Grant': data.grant},
            body: JSON.stringify({item: item.id, answer}), signal: AbortSignal.timeout(8000),
          });
          if (!response.ok) throw new Error('The quiz answer could not be saved.');
          feedback = await response.json();
          // This message only prompts a fresh authenticated read in open app tabs.
          await announceProgress(data.owner);
        }
        await show({...data, updated: true, feedback});
        return;
      } catch (_) {
        // The existing session is available if background submission fails.
      }
    }
  }
  if (action === 'reveal' || action === 'next') {
    await show({...data, updated: true, revealed: action === 'reveal',
      index: (data.index || 0) + (action === 'next' ? 1 : 0)});
    return;
  }
  const target = new URL(`#/study-plans/${data.plan}/sessions/${data.session}?notification=1`, appUrl);
  const question = data.mode === 'quiz' ? data.items[data.index || 0]?.id : null;
  if (question && !data.test) target.hash += `&question=${encodeURIComponent(question)}`;
  if (action === 'review') {
    if (data.test) {
      notification.close();
      return;
    }
    try {
      const response = await fetch(`${binding.api}/study-plans/${data.plan}/sessions/${data.session}/notification-progress`, {
        method: 'PUT',
        headers: {'Content-Type': 'application/json', 'X-Study-Progress-Grant': data.grant},
        body: JSON.stringify({reviewed: data.items.map(item => item.id)}),
      });
      if (response.ok) {
        notification.close();
        await announceProgress(data.owner);
        return;
      }
    } catch (_) {
      // Open the stored session when the background save cannot be confirmed.
    }
  }
  notification.close();
  await self.clients.openWindow(target.href);
}

self.addEventListener('notificationclick', event => {
  const key = event.notification.tag || event.notification.data.session;
  if (pendingActions.has(key)) return;
  pendingActions.add(key);
  event.waitUntil(interact(event.notification, event.action).finally(() => pendingActions.delete(key)));
});
