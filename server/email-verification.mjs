import {createPasswordReset, smtpMailer} from './password-reset.mjs';

// A separate challenge store prevents password-reset codes from being used
// for signup. Only the mailbox receives the secret; HTTP returns an opaque ID.
export function createEmailVerification({sendMail = smtpMailer(process.env, 'email'), now = Date.now} = {}) {
  return createPasswordReset({sendMail, now, errorPrefix: 'EMAIL'});
}
