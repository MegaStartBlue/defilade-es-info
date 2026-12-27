// Lists logged texts that are really untranslated English (not Spanish output, names, or numbers)
const fs=require('fs'),D=require('path').join(__dirname, '../mod/defilade_zh') + '/';
const ui=JSON.parse(fs.readFileSync(D+'messages_es.json','utf8')).ui;
const pats=JSON.parse(fs.readFileSync(D+'patterns_es.json','utf8')).map(p=>{try{return new RegExp(p.regex)}catch{return null}}).filter(Boolean);
const norm=s=>s.replace(/\s+/g,' ').trim().toLowerCase();
const es=new Set(Object.values(ui).map(v=>norm(String(v)))),en=new Set(Object.keys(ui).map(k=>norm(k.replace(/^.*\x04/,''))));
const L=fs.readFileSync(process.argv[2],'utf8').split('\n').slice(1).filter(Boolean).map(l=>{const [c,x,...t]=l.split('\t');return{c:+c,x,t:t.join('\t')}});
const spanish=/[áéíóúñ¿¡]|\b(el|la|los|las|del|una|con|para|por|sin|que|tus|hombres|de|en|al|y)\b/i;
const out=L.filter(r=>/[A-Za-z]{3}/.test(r.t)&&!es.has(norm(r.t))&&!spanish.test(r.t)&&!pats.some(p=>p.test(r.t)));
const notes=out.filter(r=>r.t.length>0&&/^[a-z"]/.test(r.t)&&r.t.length>45&&!r.x);
const rest=out.filter(r=>!notes.includes(r));
console.log('total',L.length,'english',out.length,'notes-like',notes.length,'rest',rest.length);
const g={};for(const r of rest){const k=r.t.replace(/\d+([.,]\d+)?/g,'#');(g[k]=g[k]||{n:0,x:r.x,e:r.t,k:en.has(norm(r.t))}).n+=r.c}
const a=Object.values(g).sort((p,q)=>q.n-p.n);console.log('groups',a.length);for(const r of a)console.log(r.n+(r.k?' KNOWN':''),'|',r.x.replace('scripts/',''),'|',JSON.stringify(r.e.slice(0,230)));
// Long sentences in lower case are often the game's own notes, but help lines look the same: always show them.
for(const r of notes)console.log('NOTE |',JSON.stringify(r.t.slice(0,230)));
