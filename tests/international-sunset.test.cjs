/* eslint-disable @typescript-eslint/no-require-imports */
const {test}=require('node:test');
const assert=require('node:assert/strict');
const ts=require('typescript');
require.extensions['.ts']=(module,filename)=>module._compile(ts.transpileModule(require('node:fs').readFileSync(filename,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022,esModuleInterop:true}}).outputText,filename);
const {sabbathDates,localSunsetTime,getSabbathSunset}=require('../lib/sunset.ts');
const {sunsetPlace}=require('../lib/city-locations.ts');
const catalogue=require('../content/locations/cities.json');

test('international dates use the selected city, not Rwanda or the server zone',()=>{
 const now=new Date('2026-12-05T23:30:00Z');
 assert.deepEqual(sabbathDates(now,'America/New_York'),{friday:'2026-12-04',saturday:'2026-12-05'});
 assert.deepEqual(sabbathDates(now,'Pacific/Auckland'),{friday:'2026-12-11',saturday:'2026-12-12'});
 assert.equal(localSunsetTime('2026-01-09T22:00:00Z','America/New_York'),'2026-01-09T17:00:00-05:00');
 assert.equal(localSunsetTime('2026-07-10T22:00:00Z','America/New_York'),'2026-07-10T18:00:00-04:00');
 assert.equal(localSunsetTime('2026-12-11T12:00:00Z','Asia/Kathmandu'),'2026-12-11T17:45:00+05:45');
});
test('all bundled cities have usable coordinates, countries and time zones',()=>{
 assert.ok(catalogue.cities.length>25000);
 const ids=new Set(),zones=new Set();
 for(const row of catalogue.cities){
  assert.ok(!ids.has(row[0]));ids.add(row[0]);zones.add(row[7]);
  assert.ok(row[1] && catalogue.countries[row[3]]);
  assert.ok(Number.isFinite(row[5]) && Math.abs(row[5])<=90);
  assert.ok(Number.isFinite(row[6]) && Math.abs(row[6])<=180);
 }
 for(const timeZone of zones)assert.doesNotThrow(()=>new Intl.DateTimeFormat('en',{timeZone}));
 assert.equal(sunsetPlace('kigali').timeZone,'Africa/Kigali');
 assert.equal(sunsetPlace('gn-2988507').name,'Paris');
 assert.equal(sunsetPlace('gn-5128581').timeZone,'America/New_York');
 assert.equal(sunsetPlace('../invalid'),undefined);
});
test('sunset calls carry the selected zone and preserve the selected local clock',async()=>{
 const saved=global.fetch,calls=[];
 global.fetch=async value=>{const u=new URL(value);calls.push(u);return Response.json({sunset:u.searchParams.get('date')+'T22:00:00Z'});};
 try{
  const result=await getSabbathSunset(sunsetPlace('gn-5128581'),new Date('2026-07-06T12:00:00Z'),1);
  assert.equal(result.friday,'2026-07-17');
  assert.equal(result.begins,'2026-07-17T18:00:00-04:00');
  assert.ok(calls.every(u=>u.searchParams.get('tz')==='America/New_York'));
  assert.equal(result.status,'available');
 }finally{global.fetch=saved;}
});
test('polar and transition days never invent a sunset or a Sabbath greeting',async()=>{
 const saved=global.fetch;
 try{
  for(const status of ['midnight_sun','polar_night','normal']){
   global.fetch=async()=>Response.json({sunset:null,sun_status:status});
   const result=await getSabbathSunset({id:'polar',name:'Tromsø',timeZone:'Europe/Oslo',lat:69.65,lng:18.96},new Date('2026-06-01T12:00:00Z'));
   assert.equal(result.status,'no-sunset');assert.equal(result.begins,'');assert.equal(result.ends,'');
  }
 }finally{global.fetch=saved;}
});
