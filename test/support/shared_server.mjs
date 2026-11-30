import {createAiServer} from '../../server/index.mjs';
import {createSharedStore} from '../../server/shared-store.mjs';
import {hashOperatorPassword} from '../../server/admin-auth.mjs';
import {createPasswordReset} from '../../server/password-reset.mjs';
const shared=createSharedStore({path:':memory:',operator:await hashOperatorPassword('FixturePass123!')});
const server=createAiServer({shared,apiKey:'',passwordReset:createPasswordReset({sendMail:null})});
server.listen(0,'127.0.0.1',()=>console.log(JSON.stringify({port:server.address().port})));
process.on('SIGTERM',()=>server.close(()=>{shared.close();process.exit(0);}));
