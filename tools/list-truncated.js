// Lists texts the game had to shorten with an ellipsis: full text -> shortest form shown
const fs=require('fs');const T=fs.readFileSync(process.argv[2],'utf8').split('\n').slice(1).map(l=>l.split('\t').slice(2).join('\t')).filter(Boolean);
const cut=T.filter(t=>t.endsWith('…')).map(t=>t.slice(0,-1));const r={};
const full=[...new Set(T.filter(t=>!t.endsWith('…')))];
for(const c of cut){let root=cut.filter(x=>x.startsWith(c)).sort((a,b)=>b.length-a.length)[0];(r[root]??=[]).push(c.length)}
for(const k of Object.keys(r).sort())console.log(k.length,'->',Math.min(...r[k]),JSON.stringify(k));
