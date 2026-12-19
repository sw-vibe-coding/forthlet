const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({deviceScaleFactor:3});
for(const f of ['power','vectors']){await p.goto('file://'+require('path').join(__dirname,'..','..','images',f+'-light.svg'));
const e=await p.$('svg');await e.screenshot({path:require('path').join(__dirname,f+'.png'),omitBackground:false});}
await b.close();})();
