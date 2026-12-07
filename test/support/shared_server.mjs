import {createEmailVerification} from '../../server/email-verification.mjs';
import {createAiServer} from '../../server/index.mjs';
import {createSharedStore} from '../../server/shared-store.mjs';
import {hashOperatorPassword} from '../../server/admin-auth.mjs';
import {createPasswordReset} from '../../server/password-reset.mjs';
const inbox = new Map();
const verification = createEmailVerification({sendMail:async(email,code)=>inbox.set(email,code)});
const shared=createSharedStore({emailVerification:verification,path:':memory:',operator:await hashOperatorPassword('FixturePass123!')});
const server=createAiServer({shared,apiKey:'',passwordReset:createPasswordReset({sendMail:null})});
// Test-only fake mailbox; this endpoint is never imported by the app server.
const productionHandler = server.listeners('request')[0];
server.removeAllListeners('request');
server.on('request', (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (url.pathname === '/test-mail') {
    res.writeHead(200, {'Content-Type':'application/json'});
    res.end(JSON.stringify({code:inbox.get(url.searchParams.get('email'))}));
    return;
  }
  productionHandler(req, res);
});
server.listen(0,'127.0.0.1',()=>console.log(JSON.stringify({port:server.address().port})));
process.on('SIGTERM',()=>server.close(()=>{shared.close();process.exit(0);}));
