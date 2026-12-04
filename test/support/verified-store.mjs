// Test fixture only. Existing feature tests use real challenges with a fake inbox.
// Authentication security tests use the raw production store instead.
import {createSharedStore as realStore} from '../../server/shared-store.mjs';
import {createEmailVerification} from '../../server/email-verification.mjs';
export function createSharedStore(options) {
  const inbox = new Map(), proofs = new Map();
  const emailVerification = createEmailVerification({now: options.now,
    sendMail: async (email, code) => inbox.set(email, code)});
  const store = realStore({...options, emailVerification});
  const handle = store.handle.bind(store);
  store.handle = async (action, data, ...args) => {
    if (action === 'signup' && !data.challengeId && !data.email.endsWith('.local') && !data.email.endsWith('@demo.invalid')) {
      const email = data.email.trim().toLowerCase();
      if (!proofs.has(email)) {
        const challenge = await handle('email-request', {email});
        proofs.set(email, {challengeId: challenge.challengeId, code: inbox.get(email)});
      }
      data = {...data, ...proofs.get(email)};
    }
    return handle(action, data, ...args);
  };
  return store;
}
