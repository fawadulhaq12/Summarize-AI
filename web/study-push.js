(() => {
  const registration = () => navigator.serviceWorker.register(
    new URL('study-push/worker.js', document.baseURI),
    {updateViaCache: 'none'},
  );
  const cacheName = 'recall-study-push';
  const binding = new URL('study-push/binding', document.baseURI);
  let version = 0;
  let enablingOwner;

  const permission = () => !window.isSecureContext || !('Notification' in window) ||
    !('PushManager' in window) || !('serviceWorker' in navigator) || !('caches' in window)
    ? 'unsupported' : Notification.permission;
  window.studyPushPermission = permission;
  window.requestStudyPushPermission = async () => {
    const current = permission();
    return current === 'default' ? Notification.requestPermission() : current;
  };

  window.enableStudyPush = async (keyRequest, owner, api, force = false) => {
    keyRequest.catch(() => {});
    if (permission() === 'unsupported') {
      throw new Error('Chrome study notifications are unsupported.');
    }
    const current = ++version;
    enablingOwner = owner;
    try {
      if (permission() !== 'granted') throw new Error('Chrome notification permission is off.');
      const key = await keyRequest;
      const worker = await registration();
      if (worker.active) await worker.update();
      const installing = worker.installing || worker.waiting;
      if (!worker.active || installing) {
        await new Promise((resolve, reject) => {
          if (!installing) return reject(new Error('Service worker is unavailable.'));
          const timer = setTimeout(() => {
            installing.removeEventListener('statechange', check);
            reject(new Error('Service worker did not start.'));
          }, 10000);
          const check = () => {
            if (installing.state === 'activated' || installing.state === 'redundant') {
              clearTimeout(timer);
              installing.removeEventListener('statechange', check);
              if (installing.state === 'activated') resolve();
              else reject(new Error('Service worker is unavailable.'));
            }
          };
          installing.addEventListener('statechange', check);
          check();
        });
      }
      const cache = await caches.open(cacheName);
      const previous = await (await cache.match(binding))?.json();
      let subscription = await worker.pushManager.getSubscription();
      const subscriptionKey = subscription?.options.applicationServerKey;
      const storedKey = subscriptionKey && btoa(String.fromCharCode(...new Uint8Array(subscriptionKey)))
        .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
      const replace = force || !subscription || previous?.owner !== owner || storedKey !== key;
      if (subscription && replace) {
        await subscription.unsubscribe();
        subscription = null;
      }
      subscription ||= await worker.pushManager.subscribe({userVisibleOnly: true, applicationServerKey: key});
      if (current !== version) {
        await subscription.unsubscribe();
        throw new Error('The signed-in account changed.');
      }
      const revision = previous && !replace ? previous.revision : crypto.randomUUID();
      await cache.put(binding, new Response(JSON.stringify({owner, api, revision})));
      return JSON.stringify({ ...subscription.toJSON(), owner, revision, policy_version: 2 });
    } finally {
      if (current === version) enablingOwner = undefined;
    }
  };

  window.clearStudyPush = async (owner, enabled) => {
    if (!('serviceWorker' in navigator) || !('caches' in window)) return '';
    const cache = await caches.open(cacheName);
    const previous = await (await cache.match(binding))?.json();
    if (enabled && (previous?.owner === owner || enablingOwner === owner)) return '';
    ++version;
    enablingOwner = undefined;
    await cache.delete(binding);
    await cache.delete(new URL('study-push/last-chrome-receipt', document.baseURI));
    const worker = await navigator.serviceWorker.getRegistration(new URL('study-push/', document.baseURI));
    if (!worker) return '';
    for (const notice of await worker.getNotifications()) notice.close();
    const subscription = await worker.pushManager.getSubscription();
    if (!subscription) return '';
    await subscription.unsubscribe();
    return subscription.endpoint;
  };

  window.ownedStudyPush = async owner => {
    if (!('Notification' in window) || Notification.permission !== 'granted' ||
        !('caches' in window) || !('serviceWorker' in navigator)) return null;
    const cache = await caches.open(cacheName);
    const previous = await (await cache.match(binding))?.json();
    if (previous?.owner !== owner) return null;
    const worker = await navigator.serviceWorker.getRegistration(new URL('study-push/', document.baseURI));
    return (await worker?.pushManager.getSubscription())?.endpoint ?? '';
  };

  window.reconcileTaskPush = async (owner, rawTasks) => {
    if (!('serviceWorker' in navigator)) return;
    const worker = await navigator.serviceWorker.getRegistration(new URL('study-push/', document.baseURI));
    if (!worker) return;
    const tasks = JSON.parse(rawTasks);
    for (const notice of await worker.getNotifications()) {
      const data = notice.data;
      if (data?.mode === 'task' && (data.owner !== owner || tasks[data.task] !== Date.parse(data.at))) notice.close();
    }
  };
})();
window.onStudyQuizProgress = callback => {
  const worker = navigator.serviceWorker;
  const listener = event => {
    if (event.data?.type === 'studyQuizProgress' && typeof event.data.owner === 'string') {
      callback(event.data.owner);
    }
  };
  worker?.addEventListener('message', listener);
  return () => worker?.removeEventListener('message', listener);
};
