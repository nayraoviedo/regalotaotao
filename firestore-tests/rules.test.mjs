import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, updateDoc, writeBatch, collection, addDoc, serverTimestamp, deleteDoc, deleteField, query, where, Timestamp, arrayUnion } from 'firebase/firestore';
import fs from 'fs';
const env = await initializeTestEnvironment({ projectId: 'demo-taotao', firestore: { rules: fs.readFileSync("../firestore.rules",'utf8'), host:'127.0.0.1', port:8080 } });
const db = (u) => env.authenticatedContext(u).firestore();
const ok=(n,p)=>assertSucceeds(p).then(()=>console.log('OK  ',n),e=>{console.log('FAIL',n,e.message);process.exitCode=1});
const no=(n,p)=>assertFails(p).then(()=>console.log('OK  ',n),e=>{console.log('FAIL',n,'(debía fallar)');process.exitCode=1});
async function profile(u, code){ const d=db(u); const b=writeBatch(d); b.set(doc(d,'pairCodes',code),{uid:u}); b.set(doc(d,'users',u),{name:u,pairCode:code,coupleId:null,fcmTokens:[]}); return b.commit(); }
function link(me, partner, id){ const d=db(me); const b=writeBatch(d); b.set(doc(d,'couples',id),{members:[me,partner],startDate:null}); b.update(doc(d,'users',me),{coupleId:id}); b.update(doc(d,'users',partner),{coupleId:id}); return b.commit(); }
await ok('crear perfil A', profile('A','AAAAAA'));
await ok('crear perfil B', profile('B','BBBBBB'));
await ok('crear perfil C', profile('C','CCCCCC'));
await ok('leer código ajeno', getDoc(doc(db('A'),'pairCodes','BBBBBB')));
await no('A no lee perfil de B antes de vincularse', getDoc(doc(db('A'),'users','B')));
await ok('A se vincula con B', link('A','B','c1'));
await ok('A lee perfil de B', getDoc(doc(db('A'),'users','B')));
await no('C no lee perfil de B', getDoc(doc(db('C'),'users','B')));
await no('C no puede robar a B', link('C','B','c2'));
await no('C no lee la pareja', getDoc(doc(db('C'),'couples','c1')));
await ok('B lee la pareja', getDoc(doc(db('B'),'couples','c1')));
await ok('A guarda su ánimo', setDoc(doc(db('A'),'couples/c1/moods/A'),{mood:'feliz'}));
await no('A no cambia el ánimo de B', setDoc(doc(db('A'),'couples/c1/moods/B'),{mood:'triste'}));
await ok('B ve el ánimo de A', getDoc(doc(db('B'),'couples/c1/moods/A')));
await no('C no ve el ánimo', getDoc(doc(db('C'),'couples/c1/moods/A')));
await ok('A nota privada', setDoc(doc(db('A'),'users/A/privateNotes/n1'),{authorId:'A',text:'x'}));
await no('B no lee nota privada de A', getDoc(doc(db('B'),'users/A/privateNotes/n1')));
await ok('A nota con lista para los dos', setDoc(doc(db('A'),'couples/c1/notes/nl1'),{authorId:'A',text:'',items:[{t:'Pan',h:false}]}));
await ok('B marca un pendiente de A', updateDoc(doc(db('B'),'couples/c1/notes/nl1'),{items:[{t:'Pan',h:true}]}));
await ok('B quita un pendiente de A', updateDoc(doc(db('B'),'couples/c1/notes/nl1'),{items:[]}));
await no('B no cambia el texto de la nota de A', updateDoc(doc(db('B'),'couples/c1/notes/nl1'),{text:'otro'}));
await no('B no borra la nota de A', deleteDoc(doc(db('B'),'couples/c1/notes/nl1')));
await no('C no marca pendientes', updateDoc(doc(db('C'),'couples/c1/notes/nl1'),{items:[]}));
// Nota privada compartida: la pareja la marca como leída.
await ok('A comparte una nota privada', setDoc(doc(db('A'),'couples/c1/notes/np1'),{authorId:'A',text:'te quiero',fromPrivate:true,leidaEn:null,leidaPor:null,avisarLeida:true}));
await no('B no la marca leída por otra persona', updateDoc(doc(db('B'),'couples/c1/notes/np1'),{leidaEn:serverTimestamp(),leidaPor:'C'}));
await no('B no cambia el texto al marcarla', updateDoc(doc(db('B'),'couples/c1/notes/np1'),{leidaEn:serverTimestamp(),leidaPor:'B',text:'otro'}));
await ok('B la marca como leída', updateDoc(doc(db('B'),'couples/c1/notes/np1'),{leidaEn:serverTimestamp(),leidaPor:'B'}));
await no('B no la vuelve a marcar', updateDoc(doc(db('B'),'couples/c1/notes/np1'),{leidaEn:serverTimestamp(),leidaPor:'B'}));
await no('C no marca notas', updateDoc(doc(db('C'),'couples/c1/notes/np1'),{leidaEn:serverTimestamp(),leidaPor:'C'}));
await no('B no marca leída una nota normal de A', updateDoc(doc(db('B'),'couples/c1/notes/nl1'),{leidaEn:serverTimestamp(),leidaPor:'B'}));
// Borrar una nota compartida (leída o no) y volverla privada.
const compartida = (id, texto) => setDoc(doc(db('A'),`couples/c1/notes/${id}`),{authorId:'A',text:texto,fromPrivate:true,leidaEn:null,leidaPor:null,avisarLeida:true});
const leer = (quien, id) => updateDoc(doc(db(quien),`couples/c1/notes/${id}`),{leidaEn:serverTimestamp(),leidaPor:quien});
await ok('A comparte una nota para borrarla sin leer', compartida('np2','sin leer'));
await no('B no borra la nota compartida de A', deleteDoc(doc(db('B'),'couples/c1/notes/np2')));
await ok('A borra su nota compartida sin leer', deleteDoc(doc(db('A'),'couples/c1/notes/np2')));
await ok('A comparte una nota para borrarla leída', compartida('np3','leída'));
await ok('B marca leída la nota que A borrará', leer('B','np3'));
await no('B no borra la nota compartida ya leída de A', deleteDoc(doc(db('B'),'couples/c1/notes/np3')));
await ok('A borra su nota compartida ya leída', deleteDoc(doc(db('A'),'couples/c1/notes/np3')));
await ok('A comparte una nota para volverla privada', compartida('np4','privada otra vez'));
await ok('B marca leída la nota que A volverá privada', leer('B','np4'));
await no('B no vuelve privada la nota compartida de A', deleteDoc(doc(db('B'),'couples/c1/notes/np4')));
await ok('A vuelve privada su nota ya leída', deleteDoc(doc(db('A'),'couples/c1/notes/np4')));
await ok('A invita pomodoro', setDoc(doc(db('A'),'couples/c1/pomodoros/p1'),{invitedBy:'A',invitee:'B',minutes:25,status:'pending',startedAt:null}));
await no('A no puede aceptar su propia invitación', updateDoc(doc(db('A'),'couples/c1/pomodoros/p1'),{status:'accepted'}));
await ok('A invita a otra sesión', setDoc(doc(db('A'),'couples/c1/pomodoros/p2'),{invitedBy:'A',invitee:'B',minutes:25,status:'pending',startedAt:null}));
await no('A no cambia el tiempo de su invitación pendiente', updateDoc(doc(db('A'),'couples/c1/pomodoros/p2'),{minutes:50}));
await no('B no acepta con más de 60 min', updateDoc(doc(db('B'),'couples/c1/pomodoros/p2'),{status:'accepted',startedAt:serverTimestamp(),minutes:90}));
await ok('B acepta subiendo el tiempo a 30 min', updateDoc(doc(db('B'),'couples/c1/pomodoros/p2'),{status:'accepted',startedAt:serverTimestamp(),minutes:30}));
await no('ya aceptada, nadie cambia el tiempo', updateDoc(doc(db('B'),'couples/c1/pomodoros/p2'),{status:'finished',minutes:5}));
await ok('B acepta', updateDoc(doc(db('B'),'couples/c1/pomodoros/p1'),{status:'accepted',startedAt:serverTimestamp()}));
await ok('A responde pregunta', setDoc(doc(db('A'),'couples/c1/dailyAnswers/2026-11-21'),{question:'q',answers:{A:'hola'}},{merge:true}));
await ok('B responde pregunta', setDoc(doc(db('B'),'couples/c1/dailyAnswers/2026-11-21'),{question:'q',answers:{B:'chau'}},{merge:true}));
await no('B no cambia la respuesta de A', setDoc(doc(db('B'),'couples/c1/dailyAnswers/2026-11-21'),{answers:{A:'otra'}},{merge:true}));
await ok('A saca el naipe de hoy', setDoc(doc(db('A'),'couples/c1/dailyAnswers/2026-11-22'),{carta:3,question:'q3',drawnBy:'A',answers:{}},{merge:true}));
await no('B no cambia el naipe', setDoc(doc(db('B'),'couples/c1/dailyAnswers/2026-11-22'),{carta:5,question:'q5',drawnBy:'B'},{merge:true}));
await ok('B responde el naipe', setDoc(doc(db('B'),'couples/c1/dailyAnswers/2026-11-22'),{answers:{B:'sí'}},{merge:true}));
await no('C no saca naipe', setDoc(doc(db('C'),'couples/c1/dailyAnswers/2026-11-23'),{carta:1,question:'q1',drawnBy:'C'},{merge:true}));
await ok('A te extraño', addDoc(collection(db('A'),'couples/c1/missYou'),{from:'A',to:'B'}));
await no('A no se hace pasar por B', addDoc(collection(db('A'),'couples/c1/missYou'),{from:'B',to:'A'}));
await ok('A abraza a B', addDoc(collection(db('A'),'couples/c1/abrazos'),{from:'A',to:'B',mood:'triste'}));
await ok('A manda un beso a B', addDoc(collection(db('A'),'couples/c1/besos'),{from:'A',to:'B'}));
await no('A no manda besos en nombre de B', addDoc(collection(db('A'),'couples/c1/besos'),{from:'B',to:'A'}));
await ok('A hace sonar el cascabel para B', addDoc(collection(db('A'),'couples/c1/cascabeles'),{from:'A',to:'B'}));
await no('A no hace sonar el cascabel en nombre de B', addDoc(collection(db('A'),'couples/c1/cascabeles'),{from:'B',to:'A'}));
// Buenos días y buenas noches.
await ok('A le da los buenos días a B', addDoc(collection(db('A'),'couples/c1/saludos'),{from:'A',to:'B',tipo:'dias',texto:'¡Que tengas un lindo día!',createdAt:serverTimestamp()}));
await ok('A le da las buenas noches a B sin mensaje', addDoc(collection(db('A'),'couples/c1/saludos'),{from:'A',to:'B',tipo:'noches',createdAt:serverTimestamp()}));
await no('A no saluda en nombre de B', addDoc(collection(db('A'),'couples/c1/saludos'),{from:'B',to:'A',tipo:'dias',createdAt:serverTimestamp()}));
await no('saludo de otro tipo no', addDoc(collection(db('A'),'couples/c1/saludos'),{from:'A',to:'B',tipo:'tardes',createdAt:serverTimestamp()}));
await no('mensajito de más de 140 letras no', addDoc(collection(db('A'),'couples/c1/saludos'),{from:'A',to:'B',tipo:'dias',texto:'x'.repeat(141),createdAt:serverTimestamp()}));
await no('C no saluda a B', addDoc(collection(db('C'),'couples/c1/saludos'),{from:'C',to:'B',tipo:'dias',createdAt:serverTimestamp()}));
// Planes del calendario.
{
  const { Timestamp } = await import('firebase/firestore');
  const pronto = Timestamp.fromMillis(Date.now() + 3 * 864e5);
  const plan = (u, id = 'pl1') => doc(db(u), `couples/c1/planes/${id}`);
  const nuevo = { titulo: 'Nos vemos en el aeropuerto', tipo: 'vernos', en: pronto, todoElDia: true, especial: true, nota: null, avisarEn: pronto, creadoPor: 'A', createdAt: serverTimestamp() };
  await ok('A agrega un plan', setDoc(plan('A'), nuevo));
  await ok('B ve el plan', getDoc(plan('B')));
  await no('C no ve el plan', getDoc(plan('C')));
  await no('C no agrega planes', setDoc(doc(db('C'), 'couples/c1/planes/pl2'), { ...nuevo, creadoPor: 'C' }));
  await no('A no agrega un plan a nombre de B', setDoc(plan('A', 'pl3'), { ...nuevo, creadoPor: 'B' }));
  await no('plan sin título no', setDoc(plan('A', 'pl4'), { ...nuevo, titulo: '' }));
  await no('plan de un tipo raro no', setDoc(plan('A', 'pl5'), { ...nuevo, tipo: 'fiesta' }));
  await no('plan con campos de más no', setDoc(plan('A', 'pl6'), { ...nuevo, foto: 'x' }));
  await no('no se pone pushSentFor desde la app', setDoc(plan('A', 'pl7'), { ...nuevo, pushSentFor: 'enviado' }));
  await ok('B cambia la hora del plan', updateDoc(plan('B'), { todoElDia: false, en: pronto, avisarEn: null }));
  await no('B no se lo adueña', updateDoc(plan('B'), { creadoPor: 'B' }));
  await no('nota de más de 200 letras no', updateDoc(plan('B'), { nota: 'x'.repeat(201) }));
  await no('C no borra el plan', deleteDoc(plan('C')));
  await ok('B borra el plan', deleteDoc(plan('B')));
}
// Cápsula del tiempo.
{
  const { Timestamp, increment } = await import('firebase/firestore');
  const enUnAnio = Timestamp.fromMillis(Date.now() + 365 * 864e5);
  const cap = (u) => doc(db(u), 'couples/c1/capsulas/k1');
  const nueva = { titulo: 'Para nosotros del 2027', creadaPor: 'A', abrirEl: enUnAnio, avisarEn: enUnAnio, aportes: {}, ultimo: 'A', createdAt: serverTimestamp() };
  await no('no se entierra una cápsula que ya se abrió', setDoc(cap('A'), { ...nueva, abrirEl: Timestamp.fromMillis(Date.now() - 1000), avisarEn: Timestamp.fromMillis(Date.now() - 1000) }));
  await no('C no entierra cápsulas en la pareja', setDoc(doc(db('C'), 'couples/c1/capsulas/k1'), { ...nueva, creadaPor: 'C', ultimo: 'C' }));
  await ok('A entierra una cápsula', setDoc(cap('A'), nueva));
  const guardar = (u, id, extra = {}) => { const d = db(u); const b = writeBatch(d);
    b.set(doc(d, `couples/c1/capsulas/k1/cosas/${id}`), { from: u, texto: 'hoy estamos felices', createdAt: serverTimestamp(), ...extra });
    b.update(doc(d, 'couples/c1/capsulas/k1'), { [`aportes.${u}`]: increment(1), ultimo: u }); return b.commit(); };
  await ok('A guarda algo', guardar('A', 'a1'));
  await ok('B guarda algo con foto', guardar('B', 'b1', { foto: 'abc' }));
  await no('B no lee lo guardado antes de tiempo', getDoc(doc(db('B'), 'couples/c1/capsulas/k1/cosas/b1')));
  await no('A no lee ni lo suyo antes de tiempo', getDocs(collection(db('A'), 'couples/c1/capsulas/k1/cosas')));
  await ok('B ve cuántas cosas hay', getDoc(cap('B')));
  await no('B no cambia la fecha', updateDoc(cap('B'), { abrirEl: Timestamp.fromMillis(Date.now() + 2 * 3600e3) }));
  await no('B no suma por A', updateDoc(cap('B'), { 'aportes.A': increment(1), ultimo: 'B' }));
  await no('A no borra la cápsula con cosas', deleteDoc(cap('A')));
  await no('B no cambia lo que guardó', updateDoc(doc(db('B'), 'couples/c1/capsulas/k1/cosas/b1'), { texto: 'otro' }));
  // Una que ya se abrió (sembrada sin reglas).
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'couples/c1/capsulas/k2'), { ...nueva, abrirEl: Timestamp.fromMillis(Date.now() - 1000), aportes: { A: 1 } });
    await setDoc(doc(d, 'couples/c1/capsulas/k2/cosas/x'), { from: 'A', texto: 'hola futuro' });
  });
  await ok('abierta: B lee lo que guardó A', getDocs(collection(db('B'), 'couples/c1/capsulas/k2/cosas')));
  await no('abierta: C no lee', getDocs(collection(db('C'), 'couples/c1/capsulas/k2/cosas')));
  await no('abierta: ya no se guarda nada', setDoc(doc(db('A'), 'couples/c1/capsulas/k2/cosas/tarde'), { from: 'A', texto: 'tarde', createdAt: serverTimestamp() }));
  await ok('A crea otra vacía y la borra', setDoc(doc(db('A'), 'couples/c1/capsulas/k3'), nueva).then(() => deleteDoc(doc(db('A'), 'couples/c1/capsulas/k3'))));
  await ok('A lee las respuestas de otros días', getDocs(query(collection(db('A'), 'couples/c1/dailyAnswers'), where('__name__', '>=', doc(db('A'), 'couples/c1/dailyAnswers/2026-11-01')))));
}
await no('A no abraza en nombre de B', addDoc(collection(db('A'),'couples/c1/abrazos'),{from:'B',to:'A',mood:'triste'}));
// Música juntos.
const sala = (u) => doc(db(u),'couples/c1/musica/sala');
await ok('A pone una canción', setDoc(sala('A'), {actual:{videoId:'dQw4w9WgXcQ',titulo:'x',por:'A'}, sonando:true, posicion:0, cambiadoEn:serverTimestamp(), por:'A', oyentes:{A:serverTimestamp()}}, {merge:true}));
await ok('B pausa', setDoc(sala('B'), {sonando:false, posicion:12.5, cambiadoEn:serverTimestamp(), por:'B'}, {merge:true}));
await ok('B dice que está escuchando', setDoc(sala('B'), {oyentes:{B:serverTimestamp()}}, {merge:true}));
await ok('B agrega a la cola', setDoc(sala('B'), {cola:[{videoId:'abcdefghijk',titulo:'y',por:'B'}]}, {merge:true}));
await no('B no firma como A', setDoc(sala('B'), {sonando:true, por:'A'}, {merge:true}));
await no('B no marca a A como oyente', setDoc(sala('B'), {oyentes:{A:serverTimestamp()}}, {merge:true}));
await ok('A empieza la cuenta 3-2-1', setDoc(sala('A'), {cuenta:{cancion:'Sutra',por:'A',inicio:serverTimestamp(),segundos:5}}, {merge:true}));
await no('C no ve la sala', getDoc(sala('C')));
await no('C no pone música', setDoc(sala('C'), {sonando:true, por:'C'}, {merge:true}));
await no('Solo existe la sala', setDoc(doc(db('A'),'couples/c1/musica/otra'), {sonando:true, por:'A'}));
// Recomendación del día.
const rec = (u, dia, extra={}) => ({from:u, dia, categoria:'cancion', titulo:'Sutra', nota:null, link:'https://open.spotify.com/track/abc', gusto:false, ...extra});
await ok('A recomienda una canción', setDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-23_A'), rec('A','2026-11-23')));
await ok('A cambia su recomendación', updateDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-23_A'), {categoria:'pelicula',titulo:'Chihiro',link:null}));
await ok('B ve la recomendación', getDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A')));
await no('C no ve la recomendación', getDoc(doc(db('C'),'couples/c1/recomendaciones/2026-11-23_A')));
await no('B no recomienda a nombre de A', setDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'), rec('A','2026-11-23')));
await no('A no usa un id de otro día', setDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-24_A'), rec('A','2026-11-23')));
await no('A no usa una categoría rara', setDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-22_A'), rec('A','2026-11-22',{categoria:'x'})));
await no('A no pone un link que no es web', setDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-22_A'), rec('A','2026-11-22',{link:'javascript:alert(1)'})));
await no('A no se pone corazón solita', setDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-22_A'), rec('A','2026-11-22',{gusto:true})));
await no('A no crea una con reseñas ya puestas', setDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-22_A'), rec('A','2026-11-22',{resenas:{B:{estrellas:5,texto:''}}})));
await ok('B deja su reseña', updateDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'),{'resenas.B':{estrellas:4,texto:'Lloré'}}));
await ok('A deja su reseña', updateDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-23_A'),{'resenas.A':{estrellas:5,texto:''}}));
await no('B no cambia la reseña de A', updateDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'),{'resenas.A':{estrellas:1,texto:'feo'}}));
await no('B no pone 6 estrellas', updateDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'),{'resenas.B':{estrellas:6,texto:''}}));
await no('C no reseña', updateDoc(doc(db('C'),'couples/c1/recomendaciones/2026-11-23_A'),{'resenas.C':{estrellas:3,texto:''}}));
await no('A al editar no borra las reseñas', updateDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-23_A'),{resenas:{}}));
await ok('A edita y las reseñas se quedan', updateDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-23_A'),{titulo:'El viaje de Chihiro'}));
await ok('B quita su reseña', updateDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'),{'resenas.B':deleteField()}));
await ok('B ve el historial', getDocs(query(collection(db('B'),'couples/c1/recomendaciones'))));
await ok('B marca que le gustó', updateDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'),{gusto:true}));
await no('B no cambia el título', updateDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A'),{titulo:'otra'}));
await no('B no la borra', deleteDoc(doc(db('B'),'couples/c1/recomendaciones/2026-11-23_A')));
await ok('A la borra', deleteDoc(doc(db('A'),'couples/c1/recomendaciones/2026-11-23_A')));
// Reseñas de lo que hicieron juntos.
await ok('A agrega algo por hacer', setDoc(doc(db('A'),'couples/c1/bucketList/b1'),{title:'Picnic',category:'Cita',done:false,createdBy:'A'}));
await ok('B lo marca hecho', updateDoc(doc(db('B'),'couples/c1/bucketList/b1'),{done:true}));
await ok('A reseña el picnic', updateDoc(doc(db('A'),'couples/c1/bucketList/b1'),{'resenas.A':{estrellas:5,texto:'Lo mejor'}}));
await ok('B reseña el picnic', updateDoc(doc(db('B'),'couples/c1/bucketList/b1'),{'resenas.B':{estrellas:4,texto:''}}));
await no('B no cambia la reseña de A', updateDoc(doc(db('B'),'couples/c1/bucketList/b1'),{'resenas.A':{estrellas:1,texto:''}}));
// Dramas y pelis.
const peli = {titulo:'Love Between Fairy and Devil',tipo:'drama',estado:'viendo',capitulo:0,capitulos:36,donde:'Viki',addedBy:'A'};
await ok('A agrega un drama', setDoc(doc(db('A'),'couples/c1/pelis/p1'),peli));
await no('A no agrega a nombre de B', setDoc(doc(db('A'),'couples/c1/pelis/p2'),{...peli,addedBy:'B'}));
await no('no se agrega con tipo raro', setDoc(doc(db('A'),'couples/c1/pelis/p3'),{...peli,tipo:'novela'}));
await no('no se agrega con reseñas', setDoc(doc(db('A'),'couples/c1/pelis/p4'),{...peli,resenas:{A:{estrellas:5,texto:''}}}));
await ok('una peli sin capítulos', setDoc(doc(db('B'),'couples/c1/pelis/p5'),{...peli,tipo:'pelicula',capitulos:null,addedBy:'B'}));
await ok('B suma un capítulo', updateDoc(doc(db('B'),'couples/c1/pelis/p1'),{capitulo:1,estado:'viendo'}));
await no('capítulo negativo', updateDoc(doc(db('B'),'couples/c1/pelis/p1'),{capitulo:-1}));
await no('B no cambia quién lo agregó', updateDoc(doc(db('B'),'couples/c1/pelis/p1'),{addedBy:'B'}));
await ok('A lo termina', updateDoc(doc(db('A'),'couples/c1/pelis/p1'),{capitulo:36,estado:'vista',terminadaEn:new Date()}));
await ok('A reseña el drama', updateDoc(doc(db('A'),'couples/c1/pelis/p1'),{'resenas.A':{estrellas:5,texto:'Lloré'},updatedAt:new Date()}));
await ok('B reseña el drama', updateDoc(doc(db('B'),'couples/c1/pelis/p1'),{'resenas.B':{estrellas:4,texto:''}}));
await no('B no cambia la reseña de A del drama', updateDoc(doc(db('B'),'couples/c1/pelis/p1'),{'resenas.A':{estrellas:1,texto:''}}));
await no('6 estrellas no', updateDoc(doc(db('A'),'couples/c1/pelis/p1'),{'resenas.A':{estrellas:6,texto:''}}));
await no('C no ve sus pelis', getDoc(doc(db('C'),'couples/c1/pelis/p1')));
await ok('B borra la peli', deleteDoc(doc(db('B'),'couples/c1/pelis/p5')));
await ok('A avanza un capítulo y se anota', setDoc(doc(db('A'),'couples/c1/pelis/p6'),{...peli,addedBy:'A'}).then(()=>updateDoc(doc(db('A'),'couples/c1/pelis/p6'),{capitulo:2,avanzoPor:'A'})));
await no('A no se hace pasar por B al avanzar', updateDoc(doc(db('A'),'couples/c1/pelis/p6'),{capitulo:3,avanzoPor:'B'}));
await no('la app no marca el aviso como enviado', updateDoc(doc(db('A'),'couples/c1/pelis/p6'),{pushSentFor:'3'}));
await ok('B sigue avanzando y se anota', updateDoc(doc(db('B'),'couples/c1/pelis/p6'),{capitulo:3,avanzoPor:'B'}));
// Resumen del mes: platos y capítulos solo suben, de a poco.
{
  const { increment } = await import('firebase/firestore');
  const res = (u, mes = '2026-11') => doc(db(u), `couples/c1/resumen/${mes}`);
  await ok('A anota un plato del mes', setDoc(res('A'), { platos: increment(1) }, { merge: true }));
  await ok('B anota un plato cocinado juntos', setDoc(res('B'), { platos: increment(1), platosJuntos: increment(1) }, { merge: true }));
  await ok('A anota 3 capítulos y una peli', setDoc(res('A'), { capitulos: increment(3), pelis: increment(1) }, { merge: true }));
  await ok('B lee el resumen del mes', getDoc(res('B')));
  await no('C no lee el resumen', getDoc(res('C')));
  await no('C no anota platos', setDoc(res('C'), { platos: increment(1) }, { merge: true }));
  await no('no se suman 5 platos de golpe', setDoc(res('A'), { platos: increment(5) }, { merge: true }));
  await no('no se restan capítulos', setDoc(res('A'), { capitulos: 0 }, { merge: true }));
  await no('no se agregan otros campos', setDoc(res('A'), { besos: 100 }, { merge: true }));
  await no('el mes tiene que ser yyyy-MM', setDoc(res('A', 'noviembre'), { platos: increment(1) }, { merge: true }));
  await no('no se borra el resumen', deleteDoc(res('A')));
  const r = (await getDoc(res('A'))).data();
  if (r.platos !== 2 || r.platosJuntos !== 1 || r.capitulos !== 3 || r.pelis !== 1) { console.log('FAIL resumen', r); process.exitCode = 1; } else console.log('OK   resumen suma bien');
}
const giro = {por:'A',opciones:[{id:'p1',titulo:'Uno'},{id:'p2',titulo:'Dos'}],elegida:1,jitter:0.1,token:'t1'};
await ok('A gira la ruleta', setDoc(doc(db('A'),'couples/c1/ruleta/actual'),giro));
await ok('B ve el giro', getDoc(doc(db('B'),'couples/c1/ruleta/actual')));
await ok('B gira después', setDoc(doc(db('B'),'couples/c1/ruleta/actual'),{...giro,por:'B',token:'t2'}));
await no('A no gira a nombre de B', setDoc(doc(db('A'),'couples/c1/ruleta/actual'),{...giro,por:'B'}));
await no('no cae fuera de la ruleta', setDoc(doc(db('A'),'couples/c1/ruleta/actual'),{...giro,elegida:2}));
await no('solo el doc actual', setDoc(doc(db('A'),'couples/c1/ruleta/otro'),giro));
await no('C no ve la ruleta', getDoc(doc(db('C'),'couples/c1/ruleta/actual')));
await no('C no borra la ruleta', deleteDoc(doc(db('C'),'couples/c1/ruleta/actual')));
await ok('A borra la ruleta al quitar una peli', deleteDoc(doc(db('A'),'couples/c1/ruleta/actual')));
await no('B no pone 0 estrellas', updateDoc(doc(db('B'),'couples/c1/bucketList/b1'),{'resenas.B':{estrellas:0,texto:''}}));
await no('C no reseña', updateDoc(doc(db('C'),'couples/c1/bucketList/b1'),{'resenas.C':{estrellas:3,texto:''}}));
await ok('A lo desmarca y las reseñas se quedan', updateDoc(doc(db('A'),'couples/c1/bucketList/b1'),{done:false}));
await no('no se crea con reseñas ajenas', setDoc(doc(db('A'),'couples/c1/bucketList/b2'),{title:'X',category:'Otro',done:true,resenas:{B:{estrellas:5,texto:''}}}));
await no('A no cambia su código', updateDoc(doc(db('A'),'users','A'),{pairCode:'ZZZZZZ'}));
await ok('A agrega un premio', setDoc(doc(db('A'),'couples/c1/rewards/r1'),{title:'Un abrazo',createdBy:'A'}));
await ok('A cambia su premio', updateDoc(doc(db('A'),'couples/c1/rewards/r1'),{title:'Un abrazo largo'}));
await no('B no cambia la lista de A', updateDoc(doc(db('B'),'couples/c1/rewards/r1'),{title:'Otra cosa'}));
await no('B no borra premios de A', deleteDoc(doc(db('B'),'couples/c1/rewards/r1')));
await no('B no agrega premios a nombre de A', setDoc(doc(db('B'),'couples/c1/rewards/rx'),{title:'X',createdBy:'A'}));
await ok('B agrega a su propia lista', setDoc(doc(db('B'),'couples/c1/rewards/rb'),{title:'Un postre',createdBy:'B'}));
// Pomodoro juntos: el premio solo vale si nadie se salió y pasó el tiempo.
const hace30 = new Date(Date.now()-30*60*1000);
await env.withSecurityRulesDisabled(async c=>{ const d=c.firestore();
  await setDoc(doc(d,'couples/c1/pomodoros/listo'),{invitedBy:'A',invitee:'B',minutes:25,status:'accepted',startedAt:hace30});
  await setDoc(doc(d,'couples/c1/pomodoros/salio'),{invitedBy:'A',invitee:'B',minutes:25,status:'cancelled',cancelledBy:'B',startedAt:hace30});
});
await no('B no cambia la hora de inicio', updateDoc(doc(db('B'),'couples/c1/pomodoros/p1'),{status:'finished',startedAt:hace30}));
await no('A no cambia la duración', updateDoc(doc(db('A'),'couples/c1/pomodoros/p1'),{minutes:1}));
await no('A no reclama premio de una sesión que no terminó', setDoc(doc(db('A'),'couples/c1/achievements/p1_A'),{uid:'A',kind:'pomodoro',sessionId:'p1',delivered:false}));
await ok('A sale de la sesión juntos', updateDoc(doc(db('A'),'couples/c1/pomodoros/p1'),{status:'cancelled',cancelledBy:'A'}));
await no('una sesión cancelada no se puede terminar', updateDoc(doc(db('B'),'couples/c1/pomodoros/p1'),{status:'finished'}));
await no('nadie reclama premio si alguien se salió', setDoc(doc(db('B'),'couples/c1/achievements/salio_B'),{uid:'B',kind:'pomodoro',sessionId:'salio',delivered:false}));
await ok('B termina la sesión completa', updateDoc(doc(db('B'),'couples/c1/pomodoros/listo'),{status:'finished'}));
await no('ya terminada, nadie la cancela', updateDoc(doc(db('A'),'couples/c1/pomodoros/listo'),{status:'cancelled',cancelledBy:'A'}));
await ok('A reclama el logro de la sesión completa', setDoc(doc(db('A'),'couples/c1/achievements/listo_A'),{uid:'A',kind:'pomodoro',sessionId:'listo',delivered:false}));
await no('A no lo duplica con otro id', setDoc(doc(db('A'),'couples/c1/achievements/listo_A2'),{uid:'A',kind:'pomodoro',sessionId:'listo',delivered:false}));
await no('C no ve los premios', getDoc(doc(db('C'),'couples/c1/rewards/r1')));
await ok('A guarda un logro', setDoc(doc(db('A'),'couples/c1/achievements/l1'),{uid:'A',kind:'pomodoro',taskTitle:null,rewardId:null,rewardTitle:null,delivered:false}));
await no('A no crea logros a nombre de B', setDoc(doc(db('A'),'couples/c1/achievements/l2'),{uid:'B',kind:'pomodoro',delivered:false}));
await no('B no elige el premio de A', updateDoc(doc(db('B'),'couples/c1/achievements/l1'),{rewardId:'r1',rewardTitle:'Un abrazo largo'}));
await no('B no marca entregado algo sin premio', updateDoc(doc(db('B'),'couples/c1/achievements/l1'),{delivered:true}));
await no('A no crea un logro que ya trae premio', setDoc(doc(db('A'),'couples/c1/achievements/l3'),{uid:'A',kind:'pomodoro',rewardId:'r1',rewardTitle:'Un abrazo largo',delivered:false}));
await no('A no elige un premio que no está en la lista', updateDoc(doc(db('A'),'couples/c1/achievements/l1'),{rewardId:'nope',rewardTitle:'Inventado',rewardChosenAt:serverTimestamp()}));
await ok('A elige su premio', updateDoc(doc(db('A'),'couples/c1/achievements/l1'),{rewardId:'r1',rewardTitle:'Un abrazo largo',rewardChosenAt:serverTimestamp()}));
await ok('A agrega otro premio a la lista', setDoc(doc(db('A'),'couples/c1/rewards/r2'),{title:'Un postre',createdBy:'A'}));
await no('A no elige un segundo premio para la misma sesión', updateDoc(doc(db('A'),'couples/c1/achievements/l1'),{rewardId:'r2',rewardTitle:'Un postre',rewardChosenAt:serverTimestamp()}));
await ok('B ve el premio de A', getDoc(doc(db('B'),'couples/c1/achievements/l1')));
await no('A no se marca su premio como entregado', updateDoc(doc(db('A'),'couples/c1/achievements/l1'),{delivered:true}));
await ok('B marca el premio como entregado', updateDoc(doc(db('B'),'couples/c1/achievements/l1'),{delivered:true}));
await no('A no cambia un premio ya entregado', updateDoc(doc(db('A'),'couples/c1/achievements/l1'),{rewardTitle:'Otro'}));
await no('C no ve los logros', getDoc(doc(db('C'),'couples/c1/achievements/l1')));
await ok('A marca su parte de hoy en la racha', setDoc(doc(db('A'),'couples/c1/racha/2026-11-22'),{hechos:{A:true}},{merge:true}));
await ok('B marca su parte del mismo día', setDoc(doc(db('B'),'couples/c1/racha/2026-11-22'),{hechos:{B:true}},{merge:true}));
await no('A no marca a B en la racha', setDoc(doc(db('A'),'couples/c1/racha/2026-11-23'),{hechos:{B:true}},{merge:true}));
await no('A no se desmarca en la racha', setDoc(doc(db('A'),'couples/c1/racha/2026-11-22'),{hechos:{A:false}},{merge:true}));
await no('A no usa un id que no es fecha', setDoc(doc(db('A'),'couples/c1/racha/hola'),{hechos:{A:true}}));
await no('C no ve la racha', getDoc(doc(db('C'),'couples/c1/racha/2026-11-22')));
await ok('A guarda su premio de 7 días de racha', setDoc(doc(db('A'),'couples/c1/achievements/racha7_2026-11-16_A'),{uid:'A',kind:'racha',meta:7,inicio:'2026-11-16',taskTitle:'Racha de 7 días',sessionId:null,rewardId:null,rewardTitle:null,delivered:false}));
await no('A no inventa una meta de 5 días', setDoc(doc(db('A'),'couples/c1/achievements/racha5_2026-11-16_A'),{uid:'A',kind:'racha',meta:5,inicio:'2026-11-16',delivered:false}));
await no('A no repite el premio de racha con otro id', setDoc(doc(db('A'),'couples/c1/achievements/otro'),{uid:'A',kind:'racha',meta:7,inicio:'2026-11-16',delivered:false}));
await ok('A elige su premio de la racha', updateDoc(doc(db('A'),'couples/c1/achievements/racha7_2026-11-16_A'),{rewardId:'r1',rewardTitle:'Un abrazo largo',rewardChosenAt:serverTimestamp()}));
await ok('A guarda su premio de 7 días respondiendo la pregunta', setDoc(doc(db('A'),'couples/c1/achievements/preguntas7_2026-11-16_A'),{uid:'A',kind:'preguntas',meta:7,inicio:'2026-11-16',taskTitle:'7 días respondiendo la pregunta',sessionId:null,rewardId:null,rewardTitle:null,delivered:false}));
await no('A no usa el id de la racha de pareja para el de preguntas', setDoc(doc(db('A'),'couples/c1/achievements/racha30_2026-11-16_A'),{uid:'A',kind:'preguntas',meta:30,inicio:'2026-11-16',delivered:false}));
await ok('A crea su tarea', setDoc(doc(db('A'),'users/A/pomodoroTasks/t1'),{title:'Leer',pomodoros:0,done:false}));
await no('B no ve las tareas de A', getDoc(doc(db('B'),'users/A/pomodoroTasks/t1')));
await ok('A escribe una carta a B', setDoc(doc(db('A'),'couples/c1/letters/k1'),{from:'A',to:'B',motivo:'triste',cuando:'estés triste',text:'Te quiero',papel:'cuadricula',openedAt:null}));
await no('A no se escribe a sí misma', setDoc(doc(db('A'),'couples/c1/letters/k2'),{from:'A',to:'A',cuando:'x',text:'hola',openedAt:null}));
await no('A no firma como B', setDoc(doc(db('A'),'couples/c1/letters/k3'),{from:'B',to:'A',cuando:'x',text:'hola',openedAt:null}));
await no('A no manda cartas ya abiertas', setDoc(doc(db('A'),'couples/c1/letters/k4'),{from:'A',to:'B',cuando:'x',text:'hola',openedAt:serverTimestamp()}));
await ok('A pega foto, enlace y stickers en su carta', setDoc(doc(db('A'),'couples/c1/letters/k5'),{from:'A',to:'B',motivo:'triste',cuando:'estés triste',text:'Mira',papel:'cuadricula',openedAt:null,foto:'abc',enlace:'https://youtube.com/x',stickers:['luna','beso']}));
await no('A no pega un enlace raro', setDoc(doc(db('A'),'couples/c1/letters/k6'),{from:'A',to:'B',cuando:'x',text:'hola',openedAt:null,enlace:'javascript:alert(1)'}));
await no('A no pega más de 5 stickers', setDoc(doc(db('A'),'couples/c1/letters/k7'),{from:'A',to:'B',cuando:'x',text:'hola',openedAt:null,stickers:['a','b','c','d','e','f']}));
await no('C no lee las cartas', getDoc(doc(db('C'),'couples/c1/letters/k1')));
await no('A no marca abierta la carta que escribió', updateDoc(doc(db('A'),'couples/c1/letters/k1'),{openedAt:serverTimestamp()}));
await no('B no cambia el texto', updateDoc(doc(db('B'),'couples/c1/letters/k1'),{text:'otro'}));
await ok('B abre la carta', updateDoc(doc(db('B'),'couples/c1/letters/k1'),{openedAt:serverTimestamp()}));
await no('B no la vuelve a cerrar', updateDoc(doc(db('B'),'couples/c1/letters/k1'),{openedAt:null}));
await no('B no borra la carta de A', deleteDoc(doc(db('B'),'couples/c1/letters/k1')));
await ok('A borra su carta', deleteDoc(doc(db('A'),'couples/c1/letters/k1')));
// Cartas de fiesta: cerradas hasta su día.
{
  const { Timestamp } = await import('firebase/firestore');
  const enDias = (d) => Timestamp.fromMillis(Date.now() + d * 86400000);
  const fiesta = (id, extra) => setDoc(doc(db('A'),'couples/c1/letters',id),{from:'A',to:'B',motivo:'navidad',cuando:'sea Navidad',text:'Feliz Navidad',papel:'cuadricula',openedAt:null,fiesta:'navidad',fiestaDia:'2026-12-25',abrirEl:enDias(30),avisarEn:enDias(30),...extra});
  await ok('A guarda una carta para Navidad', fiesta('f1'));
  await no('A no inventa fiestas', fiesta('f2',{fiesta:'otra'}));
  await no('A no guarda una carta para dentro de dos años', fiesta('f3',{abrirEl:enDias(800)}));
  await no('una carta normal no se puede cerrar', setDoc(doc(db('A'),'couples/c1/letters/f4'),{from:'A',to:'B',cuando:'x',text:'hola',openedAt:null,abrirEl:enDias(5)}));
  await no('B no abre la carta de Navidad antes de tiempo', updateDoc(doc(db('B'),'couples/c1/letters/f1'),{openedAt:serverTimestamp()}));
  await ok('B pone el aviso a la hora de su teléfono', updateDoc(doc(db('B'),'couples/c1/letters/f1'),{avisarEn:Timestamp.fromMillis(enDias(30).toMillis() + 12*3600000)}));
  await no('B no mueve el aviso a otro día', updateDoc(doc(db('B'),'couples/c1/letters/f1'),{avisarEn:enDias(3)}));
  await no('B no cambia el día de la fiesta', updateDoc(doc(db('B'),'couples/c1/letters/f1'),{abrirEl:enDias(0)}));
  await ok('A manda una carta de San Valentín el mismo día', fiesta('f5',{fiesta:'sanValentin',fiestaDia:'2026-02-14',abrirEl:enDias(0),avisarEn:null}));
  await ok('B la abre ese día', updateDoc(doc(db('B'),'couples/c1/letters/f5'),{openedAt:serverTimestamp()}));
}
// ---------- Desvincularse y volver a vincularse ----------
function unlink(me, partner, id){ const d=db(me); const b=writeBatch(d); b.update(doc(d,'couples',id),{endedAt:serverTimestamp(),endedBy:me}); b.update(doc(d,'users',me),{coupleId:null}); b.update(doc(d,'users',partner),{coupleId:null}); return b.commit(); }
function reopen(me, partner, id){ const d=db(me); const b=writeBatch(d); b.update(doc(d,'couples',id),{endedAt:null,endedBy:null}); b.update(doc(d,'users',me),{coupleId:id}); b.update(doc(d,'users',partner),{coupleId:id}); return b.commit(); }
await no('C no desvincula a A y B', unlink('C','B','c1'));
await no('A no quita el coupleId de B sin terminar la pareja', updateDoc(doc(db('A'),'users','B'),{coupleId:null}));
// Casita de los gatitos y pescaditos.
{
  const h = new Date();
  const hoy = `${h.getFullYear()}-${String(h.getMonth()+1).padStart(2,'0')}-${String(h.getDate()).padStart(2,'0')}`;
  const ganar = (u, id, mov, pescaditos, extra={}) => {
    const d = db(u); const b = writeBatch(d);
    b.set(doc(d,'couples/c1/casitaMovs',id), {uid:u, creadoEn:serverTimestamp(), ...mov});
    b.set(doc(d,'couples/c1/casita/estado'), {pescaditos, ultimoMov:id, ...extra}, {merge:true});
    return b.commit();
  };
  await ok('A responde la pregunta de hoy', setDoc(doc(db('A'),'couples/c1/dailyAnswers',hoy),{answers:{A:'sí'}},{merge:true}));
  await ok('A gana 10 por la pregunta', ganar('A',`pregunta_${hoy}_A`,{tipo:'pregunta',cantidad:10,ref:hoy},10));
  await no('A no cobra la pregunta dos veces', ganar('A',`pregunta_${hoy}_A`,{tipo:'pregunta',cantidad:10,ref:hoy},20));
  await no('B no cobra sin haber respondido', ganar('B',`pregunta_${hoy}_B`,{tipo:'pregunta',cantidad:10,ref:hoy},20));
  await ok('A respondió hace mucho', setDoc(doc(db('A'),'couples/c1/dailyAnswers/2025-01-01'),{answers:{A:'viejo'}},{merge:true}));
  await no('A no cobra un día viejo', ganar('A','pregunta_2025-01-01_A',{tipo:'pregunta',cantidad:10,ref:'2025-01-01'},20));
  await no('A no se suma de más', ganar('A',`animo_${hoy}_A`,{tipo:'animo',cantidad:5,ref:hoy},60));
  await no('A no se da 50 por el ánimo', ganar('A',`animo_${hoy}_A`,{tipo:'animo',cantidad:50,ref:hoy},60));
  await ok('A gana 5 por su ánimo', ganar('A',`animo_${hoy}_A`,{tipo:'animo',cantidad:5,ref:hoy},15));
  await ok('A gana 10 por su pomodoro', ganar('A','pomodoro_l1',{tipo:'pomodoro',cantidad:10,ref:'l1'},25));
  await no('B no cobra el pomodoro de A', ganar('B','pomodoro_l1',{tipo:'pomodoro',cantidad:10,ref:'l1'},35));
  await ok('A completa otro pomodoro', setDoc(doc(db('A'),'couples/c1/achievements/l9'),{uid:'A',kind:'pomodoro',taskTitle:null,rewardId:null,rewardTitle:null,delivered:false}));
  await no('B no cobra un logro de A', ganar('B','pomodoro_l9',{tipo:'pomodoro',cantidad:10,ref:'l9'},35));
  await no('un pomodoro solo no da 15', ganar('A','pomodoro_l9',{tipo:'pomodoro',cantidad:15,ref:'l9'},40));
  await ok('A gana 10 por el otro pomodoro', ganar('A','pomodoro_l9',{tipo:'pomodoro',cantidad:10,ref:'l9'},35));
  await no('A no cobra racha sin haberla logrado', ganar('A','racha7_2026-11-01',{tipo:'racha',meta:7,inicio:'2026-11-01',cantidad:50},85));
  await no('la racha de 7 no da 150', ganar('A','racha7_2026-11-16',{tipo:'racha',meta:7,inicio:'2026-11-16',cantidad:150},185));
  await ok('A gana 50 por la racha', ganar('A','racha7_2026-11-16',{tipo:'racha',meta:7,inicio:'2026-11-16',cantidad:50},85));
  await no('A no gasta lo que no tienen', ganar('A','compra_sofa_azul',{tipo:'compra',cantidad:-120,ref:'sofa_azul'},-35,{tenemos:['sofa_azul']}));
  await no('B no compra sin guardarlo en tenemos', ganar('B','compra_cuadro_corazon',{tipo:'compra',cantidad:-30,ref:'cuadro_corazon'},55));
  await no('B no compra regalándose pescaditos', ganar('B','compra_cuadro_corazon',{tipo:'compra',cantidad:30,ref:'cuadro_corazon'},115,{tenemos:['cuadro_corazon']}));
  await ok('B compra un cuadro con los pescaditos de los dos', ganar('B','compra_cuadro_corazon',{tipo:'compra',cantidad:-30,ref:'cuadro_corazon'},55,{tenemos:['cuadro_corazon'],puestos:{cuadro:'cuadro_corazon'}}));
  await ok('A le pone un corbatín al gatito naranja', setDoc(doc(db('A'),'couples/c1/casita/estado'),{ropa:{naranja:{cuello:'mono'}}},{merge:true}));
  await ok('A dice que el corbatín es del naranja', setDoc(doc(db('A'),'couples/c1/casita/estado'),{ropaDueno:{mono:'naranja'}},{merge:true}));
  await no('la ropa con dueño va en un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{ropaDueno:'mono'},{merge:true}));
  await ok('A apunta cuántas porciones quedan', setDoc(doc(db('A'),'couples/c1/casita/estado'),{comidas:{comida_gaseosa_cola:1}},{merge:true}));
  await no('las porciones van en un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{comidas:'una'},{merge:true}));
  await ok('A apunta cuántas semillas quedan', setDoc(doc(db('A'),'couples/c1/casita/estado'),{semillas:{tomatera:2}},{merge:true}));
  await no('las semillas van en un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{semillas:'dos'},{merge:true}));
  await ok('A pone el aviso de cosecha', setDoc(doc(db('A'),'couples/c1/casita/estado'),{avisarCosecha:new Date()},{merge:true}));
  await no('el aviso de cosecha es un timestamp', setDoc(doc(db('A'),'couples/c1/casita/estado'),{avisarCosecha:'mañana'},{merge:true}));
  await ok('A pone su foto pixelada en el cuadro', setDoc(doc(db('A'),'couples/c1/casita/estado'),{foto:Array(168).fill(4294967295)},{merge:true}));
  await ok('A pone su foto de verdad en el cuadro', setDoc(doc(db('A'),'couples/c1/casita/estado'),{fotoJpg:'x'.repeat(50000),foto:deleteField()},{merge:true}));
  await no('la foto del cuadro no puede pesar de más', setDoc(doc(db('A'),'couples/c1/casita/estado'),{fotoJpg:'x'.repeat(60001)},{merge:true}));
  await no('la foto del cuadro es texto', setDoc(doc(db('A'),'couples/c1/casita/estado'),{fotoJpg:123},{merge:true}));
  await ok('B quita la foto del cuadro', setDoc(doc(db('B'),'couples/c1/casita/estado'),{fotoJpg:deleteField()},{merge:true}));
  await no('la foto tiene que ser de 14 × 12', setDoc(doc(db('A'),'couples/c1/casita/estado'),{foto:Array(5000).fill(1)},{merge:true}));
  await ok('A quita la foto', updateDoc(doc(db('A'),'couples/c1/casita/estado'),{foto:deleteField()}));
  await ok('A elige una meta para la alcancía', setDoc(doc(db('A'),'couples/c1/casita/estado'),{meta:'cuarto_jardin'},{merge:true}));
  await ok('A deja un regalo envuelto', setDoc(doc(db('A'),'couples/c1/casita/estado'),{regalos:{cuadro_corazon:{de:'A',mensaje:'para ti'}}},{merge:true}));
  await ok('B abre el regalo', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{'regalos.cuadro_corazon':deleteField(),'puestos.cuadro':'cuadro_corazon'}));
  await no('los regalos tienen que ser un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{regalos:'x'},{merge:true}));
  // Cada uno compra lo que quiere; en pareja (pedir el sí) es opcional.
  await ok('A guarda su racha de 30', setDoc(doc(db('A'),'couples/c1/achievements/racha30_2026-10-01_A'),{uid:'A',kind:'racha',meta:30,inicio:'2026-10-01',taskTitle:'Racha de 30 días',sessionId:null,rewardId:null,rewardTitle:null,delivered:false}));
  await ok('A gana 150 por la racha de 30', ganar('A','racha30_2026-10-01',{tipo:'racha',meta:30,inicio:'2026-10-01',cantidad:150},205));
  await ok('B propone comprar el sofá azul en pareja', setDoc(doc(db('B'),'couples/c1/casita/estado'),{propuesta:{id:'sofa_azul_1',cosa:'sofa_azul',de:'B'}},{merge:true}));
  await ok('A aprueba y se compra', ganar('A','compra_sofa_azul',{tipo:'compra',cantidad:-120,ref:'sofa_azul'},85,{tenemos:['cuadro_corazon','sofa_azul'],propuesta:deleteField()}));
  await ok('una propuesta vieja se puede limpiar', setDoc(doc(db('B'),'couples/c1/casita/estado'),{propuesta:deleteField()},{merge:true}));
  await ok('A guarda otra racha de 30', setDoc(doc(db('A'),'couples/c1/achievements/racha30_2026-08-01_A'),{uid:'A',kind:'racha',meta:30,inicio:'2026-08-01',taskTitle:'Racha de 30 días',sessionId:null,rewardId:null,rewardTitle:null,delivered:false}));
  await ok('A gana otros 150', ganar('A','racha30_2026-08-01',{tipo:'racha',meta:30,inicio:'2026-08-01',cantidad:150},235));
  await ok('B compra algo grande solo, sin pedir el sí', ganar('B','compra_sofa_rosa',{tipo:'compra',cantidad:-120,ref:'sofa_rosa'},115,{tenemos:['cuadro_corazon','sofa_azul','sofa_rosa']}));
  await ok('A le pone nombre al gatito bebé', setDoc(doc(db('A'),'couples/c1/casita/estado'),{bebes:{calico:'Mochi'}},{merge:true}));
  await no('los nombres de los bebés van en un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{bebes:'Mochi'},{merge:true}));
  await ok('A pone algo en la olla para cocinar juntos', setDoc(doc(db('A'),'couples/c1/casita/estado'),{cocinando:{id:'pizza_1',receta:'pizzaAjo',nombre:'pizza de ajo',de:'A',en:1}},{merge:true}));
  await ok('B pica y sale: se anota en el libro', setDoc(doc(db('B'),'couples/c1/casita/estado'),{cocinando:deleteField(),libro:{pizzaAjo:{veces:1,primera:1,ultima:1}}},{merge:true}));
  await no('la olla tiene que ser un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{cocinando:'x'},{merge:true}));
  await no('el libro tiene que ser un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{libro:[1]},{merge:true}));
  await ok('A amasa pan y la masa crece', setDoc(doc(db('A'),'couples/c1/casita/estado'),{pan:{de:'A',en:1},avisarPan:Timestamp.fromMillis(10800001)},{merge:true}));
  await no('el pan tiene que ser un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{pan:'masa'},{merge:true}));
  await no('el aviso del pan es una fecha', setDoc(doc(db('A'),'couples/c1/casita/estado'),{avisarPan:'pronto'},{merge:true}));
  await ok('B hornea el pan', setDoc(doc(db('B'),'couples/c1/casita/estado'),{pan:deleteField(),avisarPan:deleteField(),libro:{panCasero:{veces:1,primera:1,ultima:1}}},{merge:true}));
  await ok('A riega la maceta', setDoc(doc(db('A'),'couples/c1/casita/estado'),{maceta:{etapa:0,semana:'2026-12-07',regaron:['A']}},{merge:true}));
  await no('la maceta tiene que ser un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{maceta:3},{merge:true}));
  // El Worker deja los avisos en null cuando ya avisó: la casita se
  // sigue pudiendo usar.
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(),'couples/c1/casita/estado'),{avisarCosecha:null,avisarPan:null},{merge:true});
  });
  await ok('con los avisos ya dados, B sigue regando', setDoc(doc(db('B'),'couples/c1/casita/estado'),{maceta:{etapa:1,semana:'2026-12-07',regaron:['A','B']}},{merge:true}));
  await ok('A pone una foto en el álbum', setDoc(doc(db('A'),'couples/c1/album/f1'),{jpg:'abc',de:'A',pie:'Nuestro viaje',en:serverTimestamp()}));
  await no('no se pone una foto a nombre de otro', setDoc(doc(db('A'),'couples/c1/album/f2'),{jpg:'abc',de:'B',pie:'',en:serverTimestamp()}));
  await no('la foto del álbum no puede ser enorme', setDoc(doc(db('A'),'couples/c1/album/f3'),{jpg:'x'.repeat(60001),de:'A',pie:'',en:serverTimestamp()}));
  await no('el pie de foto es corto', setDoc(doc(db('A'),'couples/c1/album/f4'),{jpg:'abc',de:'A',pie:'x'.repeat(81),en:serverTimestamp()}));
  await no('C no ve el álbum', getDoc(doc(db('C'),'couples/c1/album/f1')));
  await ok('B cambia lo que dice', updateDoc(doc(db('B'),'couples/c1/album/f1'),{pie:'Cusco'}));
  await no('B no cambia la foto', updateDoc(doc(db('B'),'couples/c1/album/f1'),{jpg:'otra'}));
  await ok('B la quita del álbum', deleteDoc(doc(db('B'),'couples/c1/album/f1')));
  await ok('B quita el cuadro', setDoc(doc(db('B'),'couples/c1/casita/estado'),{puestos:{cuadro:''}},{merge:true}));
  await no('B no se regala pescaditos', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{pescaditos:999}));
  await no('B no borra lo que compraron', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{tenemos:[]}));
  await no('nadie cambia un movimiento', updateDoc(doc(db('A'),'couples/c1/casitaMovs/compra_cuadro_corazon'),{cantidad:-1}));
  await no('nadie borra un movimiento', deleteDoc(doc(db('B'),'couples/c1/casitaMovs/pomodoro_l1')));
  await no('un movimiento suelto no entra', setDoc(doc(db('A'),'couples/c1/casitaMovs/pomodoro_l2'),{uid:'A',creadoEn:serverTimestamp(),tipo:'pomodoro',cantidad:10,ref:'l1'}));
  await ok('B ve la casita y los pescaditos', getDoc(doc(db('B'),'couples/c1/casita/estado')).then(s=>{ if(s.data().pescaditos!==115) throw new Error('pescaditos='+s.data().pescaditos); }));
  // Alcancía: ahorran juntos para una meta; lo ahorrado queda apartado.
  await ok('A pone 60 pescaditos en la alcancía', setDoc(doc(db('A'),'couples/c1/casita/estado'),{meta:'cuarto_jardin',ahorrado:60,aportes:{A:60}},{merge:true}));
  await ok('B pone 20 más', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{ahorrado:80,'aportes.B':20}));
  await no('no se ahorra más de lo que tienen', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{ahorrado:200}));
  await no('lo ahorrado no es negativo', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{ahorrado:-5}));
  await no('los aportes van en un mapa', updateDoc(doc(db('B'),'couples/c1/casita/estado'),{aportes:'mucho'}));
  await no('B no gasta lo de la alcancía en otra cosa', ganar('B','compra_lampara_luna',{tipo:'compra',cantidad:-40,ref:'lampara_luna'},75,{tenemos:['cuadro_corazon','sofa_azul','sofa_rosa','lampara_luna']}));
  await ok('quitan la meta y lo ahorrado queda libre', updateDoc(doc(db('A'),'couples/c1/casita/estado'),{meta:deleteField(),ahorrado:deleteField(),aportes:deleteField()}));
  // Cartas sorpresa animadas: 30 pescaditos, carta y pago juntos.
  const sorpresa = (u, id, cantidad, pescaditos, carta={}) => {
    const d = db(u); const b = writeBatch(d);
    b.set(doc(d,'couples/c1/letters',id), {from:u,to:u==='A'?'B':'A',motivo:'sorpresa',cuando:'te llegue esta sorpresa',text:'¡Sorpresa!',papel:'cuadricula',sorpresa:true,openedAt:null,...carta});
    b.set(doc(d,'couples/c1/casitaMovs','carta_'+id), {uid:u,creadoEn:serverTimestamp(),tipo:'carta',cantidad,ref:id});
    b.set(doc(d,'couples/c1/casita/estado'), {pescaditos, ultimoMov:'carta_'+id}, {merge:true});
    return b.commit();
  };
  await no('una carta sorpresa no sale gratis', setDoc(doc(db('A'),'couples/c1/letters/s0'),{from:'A',to:'B',motivo:'sorpresa',cuando:'te llegue esta sorpresa',text:'hola',papel:'cuadricula',sorpresa:true,openedAt:null}));
  await no('la carta sorpresa cuesta 30, no 5', sorpresa('A','s1',-5,110));
  await no('no se paga la carta de otro', sorpresa('A','s1',-30,85,{from:'B',to:'A'}));
  await ok('A manda una carta sorpresa con 30 pescaditos', sorpresa('A','s1',-30,85));
  await ok('B abre la carta sorpresa', updateDoc(doc(db('B'),'couples/c1/letters/s1'),{openedAt:serverTimestamp()}));
  // Cartas de cumpleaños y aniversario, con pastel (gratis).
  const especial = (id, extra) => setDoc(doc(db('A'),'couples/c1/letters',id),{from:'A',to:'B',motivo:'cumple',cuando:'sea tu cumpleaños',text:'¡Feliz cumple!',papel:'cuadricula',openedAt:null,...extra});
  await ok('A manda una carta de cumpleaños con pastel', especial('k1',{especial:'cumple',pastel:'gatito'}));
  await ok('y una de aniversario', especial('k2',{especial:'aniversario',pastel:'corazon'}));
  await no('no hay cartas de otra cosa', especial('k3',{especial:'boda',pastel:'fresa'}));
  await no('ni pasteles que no existen', especial('k4',{especial:'cumple',pastel:'pizza'}));
  await ok('con ramo de flores y regalitos', especial('k5ramo',{especial:'aniversario',ramo:'lila',regalitos:['peluche','chocolates']}));
  await no('ni ramos de colores que no hay', especial('k6',{especial:'aniversario',ramo:'negro'}));
  await no('ni regalitos que no existen', especial('k7',{especial:'cumple',regalitos:['auto']}));
  await ok('se guarda cuándo sembraron', setDoc(doc(db('A'),'couples/c1/casita/estado'),{sembrado:{tomatera:1764000000000}},{merge:true}));
  await no('lo sembrado es un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{sembrado:'hoy'},{merge:true}));
  await ok('recogen lo del huerto a la despensa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{despensa:{tomate:3},sembrado:{tomatera:1764000000000}},{merge:true}));
  await ok('cocinan con lo de la despensa', setDoc(doc(db('B'),'couples/c1/casita/estado'),{despensa:{tomate:1},cocinado:{receta:'sopaTomate',en:1764000000000}},{merge:true}));
  await no('la despensa es un mapa', setDoc(doc(db('A'),'couples/c1/casita/estado'),{despensa:'mucho'},{merge:true}));
  {
    const hay = (await getDoc(doc(db('B'),'couples/c1/casita/estado'))).data().pescaditos;
    console.log('pescaditos antes del repartidor:', hay);
    await no('no reciben la caja sin pagarla', setDoc(doc(db('B'),'couples/c1/casita/estado'),{despensa:{sal:4},reparto:'2026-11-23'},{merge:true}));
    await no('la caja no sale más barata', ganar('B','reparto_2026-11-23',{tipo:'reparto',cantidad:-10,ref:'2026-11-23'},hay-10,{reparto:'2026-11-23'}));
    await no('el pago es de la semana que reciben', ganar('B','reparto_2026-11-16',{tipo:'reparto',cantidad:-60,ref:'2026-11-16'},hay-60,{reparto:'2026-11-23'}));
    await ok('pagan 60 y reciben la caja del repartidor', ganar('B','reparto_2026-11-23',{tipo:'reparto',cantidad:-60,ref:'2026-11-23'},hay-60,{reparto:'2026-11-23',despensa:{sal:4,leche:4,queso:5}}));
    await ok('B compra comida con id de compra repetible', ganar('B','compra_comida_gaseosa_cola_123',{tipo:'compra',cantidad:-15,ref:'comida_gaseosa_cola'},hay-75,{tenemos:['cuadro_corazon','sofa_azul','sofa_rosa','comida_gaseosa_cola'],comidas:{comida_gaseosa_cola:1}}));
    await no('la misma semana no se paga dos veces', ganar('A','reparto_2026-11-23',{tipo:'reparto',cantidad:-60,ref:'2026-11-23'},hay-120,{reparto:'2026-11-23'}));
  }
  {
    // Mercadito, oferta del día y antojos.
    const estado = async () => (await getDoc(doc(db('B'),'couples/c1/casita/estado'))).data();
    const antes = (await estado()).pescaditos;
    await env.withSecurityRulesDisabled(async (c) => {
      await updateDoc(doc(c.firestore(),'couples/c1/casita/estado'),{pescaditos:antes+200});
    });
    let e = await estado();
    let hay = e.pescaditos; const huevos = (e.despensa||{}).huevo||0;
    await no('el mercadito no regala', ganar('B','mercado_huevo_1',{tipo:'mercado',cantidad:-1,ref:'huevo'},hay-1,{despensa:{huevo:huevos+1}}));
    await no('lo comprado entra a la despensa', ganar('B','mercado_huevo_1',{tipo:'mercado',cantidad:-4,ref:'huevo'},hay-4));
    await no('no se meten dos por el precio de uno', ganar('B','mercado_huevo_1',{tipo:'mercado',cantidad:-4,ref:'huevo'},hay-4,{despensa:{huevo:huevos+2}}));
    await no('no se vende lo que no hay', ganar('B','mercado_oro_1',{tipo:'mercado',cantidad:-4,ref:'oro'},hay-4,{despensa:{oro:1}}));
    await ok('B compra un huevo en el mercadito', ganar('B','mercado_huevo_1',{tipo:'mercado',cantidad:-4,ref:'huevo'},hay-4,{despensa:{huevo:huevos+1}}));
    await ok('A compra un tomate (10)', ganar('A','mercado_tomate_2',{tipo:'mercado',cantidad:-10,ref:'tomate'},hay-14,{despensa:{tomate:((e.despensa||{}).tomate||0)+1}}));
    hay -= 14;
    // Oferta del día.
    await no('la oferta del día no se marca sin comprar', setDoc(doc(db('A'),'couples/c1/casita/estado'),{oferta:'2026-12-13'},{merge:true}));
    await ok('A compra la oferta del día', ganar('A','compra_lampara_estrella_oferta_2026-12-13',{tipo:'compra',cantidad:-30,ref:'lampara_estrella',oferta:true},hay-30,{oferta:'2026-12-13',tenemos:arrayUnion('lampara_estrella')}));
    hay -= 30;
    await no('la oferta de hoy no se compra dos veces', ganar('B','compra_lampara_estrella_oferta_2026-12-13',{tipo:'compra',cantidad:-30,ref:'lampara_estrella'},hay-30,{oferta:'2026-12-13'}));
    // Antojos.
    const antojo = {id:'sopaTomate_1',receta:'sopaTomate',nombre:'sopa de tomate',de:'A',en:1};
    await no('no se pide un antojo a nombre de otro', setDoc(doc(db('B'),'couples/c1/casita/estado'),{antojo},{merge:true}));
    await ok('A pide un antojo', setDoc(doc(db('A'),'couples/c1/casita/estado'),{antojo},{merge:true}));
    await ok('B lo deja como está al cocinar otra cosa', setDoc(doc(db('B'),'couples/c1/casita/estado'),{cocinado:{receta:'ensalada',en:5}},{merge:true}));
    await no('el bonus es por cocinar lo que se le antojaba', ganar('B','antojo_sopaTomate_1',{tipo:'antojo',cantidad:15,ref:'sopaTomate_1'},hay+15,{antojo:deleteField(),cocinado:{receta:'ensalada',en:6}}));
    await no('el bonus es de 15', ganar('B','antojo_sopaTomate_1',{tipo:'antojo',cantidad:50,ref:'sopaTomate_1'},hay+50,{antojo:deleteField(),cocinado:{receta:'sopaTomate',en:6}}));
    await no('el antojo se cierra al cobrarlo', ganar('B','antojo_sopaTomate_1',{tipo:'antojo',cantidad:15,ref:'sopaTomate_1'},hay+15,{cocinado:{receta:'sopaTomate',en:6}}));
    await ok('cocinan juntos el antojo y ganan 15', ganar('B','antojo_sopaTomate_1',{tipo:'antojo',cantidad:15,ref:'sopaTomate_1'},hay+15,{antojo:deleteField(),cocinado:{receta:'sopaTomate',en:6}}));
    hay += 15;
    await no('un antojo cumplido no se cobra dos veces', ganar('A','antojo_sopaTomate_1',{tipo:'antojo',cantidad:15,ref:'sopaTomate_1'},hay+15,{cocinado:{receta:'sopaTomate',en:7}}));
    await env.withSecurityRulesDisabled(async (c) => {
      await updateDoc(doc(c.firestore(),'couples/c1/casita/estado'),{pescaditos:antes});
    });
    await ok('B pide otro antojo y lo quita', setDoc(doc(db('B'),'couples/c1/casita/estado'),{antojo:{...antojo,id:'x_2',de:'B'}},{merge:true}).then(()=>updateDoc(doc(db('B'),'couples/c1/casita/estado'),{antojo:deleteField()})));
  }
  {
    // Notitas en el refri, comida de la pecera y colecciones.
    const est = doc(db('A'),'couples/c1/casita/estado');
    const nota = (de, i, texto='hola') => ({id:'n'+i, de, texto, en:i});
    await ok('A pega una notita', setDoc(est,{refri:[nota('A',1)]},{merge:true}));
    await no('no se pega a nombre de otro', setDoc(est,{refri:[nota('A',1),nota('B',2)]},{merge:true}));
    await no('las notitas son cortas', setDoc(est,{refri:[nota('A',1),nota('A',2,'x'.repeat(81))]},{merge:true}));
    await no('una notita a la vez', setDoc(est,{refri:[nota('A',1),nota('A',2),nota('A',3)]},{merge:true}));
    await ok('B pega otra al final', setDoc(doc(db('B'),'couples/c1/casita/estado'),{refri:[nota('A',1),nota('B',2)]},{merge:true}));
    await no('no se cambia la notita de otro', setDoc(est,{refri:[nota('A',1),nota('B',2,'otra cosa')]},{merge:true}));
    await ok('A despega la de B', setDoc(est,{refri:[nota('A',1)]},{merge:true}));
    await no('no caben más de 6', setDoc(est,{refri:[1,2,3,4,5,6,7].map(i=>nota('A',i))},{merge:true}));
    await no('C no pega notitas en otra casita', setDoc(doc(db('C'),'couples/c1/casita/estado'),{refri:[nota('C',9)]},{merge:true}));
    const comida = {pajarito:{dia:'2026-12-17',dias:1,racha:1,por:'A'},ultima:{que:'pajarito',por:'A',dia:'2026-12-17'}};
    await ok('A le da de comer al pajarito', setDoc(est,{mascotas:comida},{merge:true}));
    await no('no se le da de comer a nombre de otro', setDoc(doc(db('B'),'couples/c1/casita/estado'),{mascotas:{...comida,ultima:{que:'pecera',por:'A',dia:'2026-12-18'}}},{merge:true}));
    const hay = (await getDoc(est)).data().pescaditos;
    await env.withSecurityRulesDisabled(async (c) => {
      await updateDoc(doc(c.firestore(),'couples/c1/casita/estado'),{tenemos:arrayUnion('piano','bateria')});
    });
    await no('la colección se cobra completa', ganar('A','coleccion_banda',{tipo:'coleccion',cantidad:40,ref:'banda'},hay+40));
    await env.withSecurityRulesDisabled(async (c) => {
      await updateDoc(doc(c.firestore(),'couples/c1/casita/estado'),{tenemos:arrayUnion('arpa')});
    });
    await no('la colección da 40', ganar('A','coleccion_banda',{tipo:'coleccion',cantidad:400,ref:'banda'},hay+400));
    await no('no hay colecciones inventadas', ganar('A','coleccion_oro',{tipo:'coleccion',cantidad:40,ref:'oro'},hay+40));
    await ok('A cobra la banda completa', ganar('A','coleccion_banda',{tipo:'coleccion',cantidad:40,ref:'banda'},hay+40));
    await no('una colección no se cobra dos veces', ganar('B','coleccion_banda',{tipo:'coleccion',cantidad:40,ref:'banda'},hay+80));
  }
  await no('la semana del repartidor es un texto', setDoc(doc(db('A'),'couples/c1/casita/estado'),{reparto:20261123},{merge:true}));
  await no('C no recibe la caja de otra pareja', setDoc(doc(db('C'),'couples/c1/casita/estado'),{reparto:'2026-11-23'},{merge:true}));
  await no('C no cocina en su casita', setDoc(doc(db('C'),'couples/c1/casita/estado'),{cocinado:{receta:'ensalada',en:1}},{merge:true}));
  await ok('B guarda su cumpleaños en su perfil', updateDoc(doc(db('B'),'users','B'),{cumple:'02-14'}));
  // Foto de perfil (JPG en base64, o su gatito).
  await ok('B se pone una foto de perfil', updateDoc(doc(db('B'),'users','B'),{foto:'/9j/'+'A'.repeat(60000)}));
  await ok('A ve la foto de B', getDoc(doc(db('A'),'users','B')).then(s=>{ if(!s.data().foto) throw new Error('sin foto'); }));
  await ok('B usa su gatito de foto', updateDoc(doc(db('B'),'users','B'),{foto:'gatito'}));
  await no('la foto no puede ser enorme', updateDoc(doc(db('B'),'users','B'),{foto:'A'.repeat(300001)}));
  await no('A no cambia la foto de B', updateDoc(doc(db('A'),'users','B'),{foto:'gatito'}));
  await ok('B quita su foto', updateDoc(doc(db('B'),'users','B'),{foto:deleteField()}));
  // Respirar con los gatitos: 8 pescaditos, una vez al día por persona.
  const hay = (await getDoc(doc(db('A'),'couples/c1/casita/estado'))).data().pescaditos;
  await no('la respiración no da 50', ganar('A',`respira_${hoy}_A`,{tipo:'respira',cantidad:50,ref:hoy},hay+50));
  await no('B no cobra la respiración de A', ganar('B',`respira_${hoy}_A`,{tipo:'respira',cantidad:8,ref:hoy},hay+8));
  await no('A no cobra la respiración de un día viejo', ganar('A','respira_2025-01-01_A',{tipo:'respira',cantidad:8,ref:'2025-01-01'},hay+8));
  await ok('A gana 8 por respirar', ganar('A',`respira_${hoy}_A`,{tipo:'respira',cantidad:8,ref:hoy},hay+8));
  await no('A no cobra la respiración dos veces', ganar('A',`respira_${hoy}_A`,{tipo:'respira',cantidad:8,ref:hoy},hay+16));
  await ok('B también gana 8 por respirar', ganar('B',`respira_${hoy}_B`,{tipo:'respira',cantidad:8,ref:hoy},hay+16));
  // Juegos de pareja: por turnos, y pescaditos al ver los resultados.
  const partida = (u, id, extra={}) => setDoc(doc(db(u),'couples/c1/juegos',id),{juego:'probable',preguntas:[1,2,3,4,5],por:u,respuestas:{[u]:['A','B','A','A','B']},terminada:false,creadaEn:serverTimestamp(),...extra});
  await no('C no empieza una partida', partida('C','j0'));
  await no('A no empieza un juego que no existe', partida('A','j0',{juego:'ajedrez'}));
  await no('A no empieza con 3 respuestas', partida('A','j0',{respuestas:{A:['A','B','A']}}));
  await no('A no responde por B al empezar', partida('A','j0',{respuestas:{A:['A','B','A','A','B'],B:['A','B','A','A','B']}}));
  await ok('A empieza ¿Quién es más probable?', partida('A','j1'));
  await ok('A empieza con preguntas propias', partida('A','jp',{juego:'adivina',preguntas:[1,-1,3,-1,5],respuestas:{A:[0,1,0,2,1]},propias:{'1':{texto:'Mi canción favorita',opciones:['Una','Otra']},'3':{texto:'Mi serie',opciones:['A','B','C']}}}));
  await no('las propias van en posiciones 0 a 4', partida('A','jq',{propias:{'7':{texto:'x'}}}));
  await no('una propia no viene vacía', partida('A','jq',{propias:{'0':{texto:''}}}));
  await no('una propia tiene de 2 a 4 respuestas', partida('A','jq',{juego:'adivina',propias:{'0':{texto:'Mi color',opciones:['Azul']}}}));
  await no('A no responde dos veces', updateDoc(doc(db('A'),'couples/c1/juegos/j1'),{'respuestas.A':['B','B','B','B','B'],terminada:true,terminadaEn:serverTimestamp()}));
  await no('B no cambia las respuestas de A', updateDoc(doc(db('B'),'couples/c1/juegos/j1'),{'respuestas.A':['B','B','B','B','B'],'respuestas.B':['A','B','A','B','A'],terminada:true,terminadaEn:serverTimestamp()}));
  const hayJ = (await getDoc(doc(db('A'),'couples/c1/casita/estado'))).data().pescaditos;
  const cobrar = (u, slot, cantidad, total, partidaId='j1', dia=hoy) => {
    const d = db(u); const b = writeBatch(d); const id = `juego_${dia}_${u}_${slot}`;
    b.set(doc(d,'couples/c1/casitaMovs',id), {uid:u, creadoEn:serverTimestamp(), tipo:'juego', cantidad, ref:dia, partida:partidaId, slot});
    b.set(doc(d,'couples/c1/casita/estado'), {pescaditos:total, ultimoMov:id}, {merge:true});
    b.update(doc(d,'couples/c1/juegos',partidaId), {[`cobros.${u}`]:id});
    return b.commit();
  };
  await no('A no cobra antes de que B juegue', cobrar('A',1,14,hayJ+14));
  await ok('B responde y la partida termina', updateDoc(doc(db('B'),'couples/c1/juegos/j1'),{'respuestas.B':['A','B','A','B','A'],terminada:true,terminadaEn:serverTimestamp()}));
  await no('B no responde otra vez', updateDoc(doc(db('B'),'couples/c1/juegos/j1'),{'respuestas.B':['A','B','A','A','B']}));
  await no('coincidieron 3: no da 14', cobrar('B',1,14,hayJ+14));
  await no('B no cobra en un lugar 4', cobrar('B',4,10,hayJ+10));
  await no('B no cobra un día viejo', cobrar('B',1,10,hayJ+10,'j1','2025-01-01'));
  await ok('B gana 10 (4 + 2×3 coincidencias)', cobrar('B',1,10,hayJ+10));
  await no('B no cobra la misma partida dos veces', cobrar('B',2,10,hayJ+20));
  await ok('A también gana 10', cobrar('A',1,10,hayJ+20));
  await ok('B empieza Adivina', partida('B','j2',{juego:'adivina',respuestas:{B:[0,1,2,3,0]}}));
  await ok('A adivina', updateDoc(doc(db('A'),'couples/c1/juegos/j2'),{'respuestas.A':[0,1,2,3,0],terminada:true,terminadaEn:serverTimestamp()}));
  await no('A no se marca vista la partida de otro', updateDoc(doc(db('A'),'couples/c1/juegos/j2'),{'cobros.B':'tope'}));
  await no('A no usa su lugar 1 dos veces', cobrar('A',1,14,hayJ+34,'j2'));
  await ok('A gana 14 por adivinar todo', cobrar('A',2,14,hayJ+34,'j2'));
  await ok('B la ve sin premio (ya no le quedaban)', updateDoc(doc(db('B'),'couples/c1/juegos/j2'),{'cobros.B':'tope'}));
  await no('nadie borra una partida', deleteDoc(doc(db('A'),'couples/c1/juegos/j2')));
  await no('C no ve las partidas', getDocs(collection(db('C'),'couples/c1/juegos')));
  await no('C no ve la casita', getDoc(doc(db('C'),'couples/c1/casita/estado')));
  await no('C no ve los movimientos', getDocs(collection(db('C'),'couples/c1/casitaMovs')));
}
await no('A no termina la pareja a nombre de B', updateDoc(doc(db('A'),'couples','c1'),{endedAt:serverTimestamp(),endedBy:'B'}));
// Juegos juntos: Dibuja y adivina.
{
  const h = new Date();
  const hoy = `${h.getFullYear()}-${String(h.getMonth()+1).padStart(2,'0')}-${String(h.getDate()).padStart(2,'0')}`;
  const R = 'couples/c1/dibujos/r1';
  const ronda = (u, id, extra={}) => setDoc(doc(db(u),'couples/c1/dibujos',id),{dibuja:u,palabra:'Pingüino',clave:'pinguino',estado:'dibujando',mensajes:[],borradoHasta:0,creadaEn:serverTimestamp(),...extra});
  const trazo = (u, n, extra={}) => setDoc(doc(db(u),`${R}/trazos`,String(n).padStart(4,'0')),{n,p:[1,2,3,4],c:0,g:14,listo:false,por:u,...extra});
  const msj = (u, t, extra={}) => ({u, t, en: Date.now(), ...extra});
  const { arrayUnion } = await import('firebase/firestore');
  await no('C no empieza una ronda', ronda('C','r0'));
  await no('A no empieza a nombre de B', ronda('A','r0',{dibuja:'B'}));
  await no('A no empieza con el chat lleno', ronda('A','r0',{mensajes:[msj('A','hola')]}));
  await ok('A empieza a dibujar', ronda('A','r1'));
  await ok('A dibuja un trazo', trazo('A',0));
  await ok('A sigue el mismo trazo', trazo('A',0,{p:[1,2,3,4,5,6],listo:true}));
  await no('B no dibuja en el turno de A', trazo('B',1));
  await no('A no hace un trazo gigante', trazo('A',1,{p:new Array(700).fill(1)}));
  await ok('B ve el dibujo en vivo', getDoc(doc(db('B'),`${R}/trazos/0000`)));
  await no('C no ve el dibujo', getDoc(doc(db('C'),`${R}/trazos/0000`)));
  await ok('A deshace su trazo', deleteDoc(doc(db('A'),`${R}/trazos/0000`)));
  await ok('B avisa que está mirando', updateDoc(doc(db('B'),R),{'viendo.B':serverTimestamp()}));
  await no('B no marca que A mira', updateDoc(doc(db('B'),R),{'viendo.A':serverTimestamp()}));
  await ok('B escribe un intento', updateDoc(doc(db('B'),R),{mensajes:arrayUnion(msj('B','pato'))}));
  await ok('A le da una pista', updateDoc(doc(db('A'),R),{mensajes:arrayUnion(msj('A','vive en el frío'))}));
  await no('B no escribe a nombre de A', updateDoc(doc(db('B'),R),{mensajes:arrayUnion(msj('A','x'))}));
  await no('B no borra el chat', updateDoc(doc(db('B'),R),{mensajes:[]}));
  await no('B no limpia el dibujo de A', updateDoc(doc(db('B'),R),{borradoHasta:3}));
  await ok('A borra todo', updateDoc(doc(db('A'),R),{borradoHasta:1}));
  await no('A no adivina su propio dibujo', updateDoc(doc(db('A'),R),{mensajes:arrayUnion(msj('A','pinguino',{a:true})),estado:'adivinada',acierto:'pinguino',adivinadaPor:'A',terminadaEn:serverTimestamp()}));
  await no('B no adivina con otra palabra', updateDoc(doc(db('B'),R),{mensajes:arrayUnion(msj('B','gato',{a:true})),estado:'adivinada',acierto:'gato',adivinadaPor:'B',terminadaEn:serverTimestamp()}));
  const hay = (await getDoc(doc(db('A'),'couples/c1/casita/estado'))).data()?.pescaditos ?? 0;
  const cobrar = (u, slot, cantidad, total, dia=hoy, ronda='r1') => {
    const d = db(u); const b = writeBatch(d); const id = `dibujo_${dia}_${u}_${slot}`;
    b.set(doc(d,'couples/c1/casitaMovs',id), {uid:u, creadoEn:serverTimestamp(), tipo:'dibujo', cantidad, ref:dia, ronda, slot});
    b.set(doc(d,'couples/c1/casita/estado'), {pescaditos:total, ultimoMov:id}, {merge:true});
    b.update(doc(d,'couples/c1/dibujos',ronda), {[`cobros.${u}`]:id});
    return b.commit();
  };
  await no('B no cobra antes de adivinar', cobrar('B',1,6,hay+6));
  await ok('B adivina', updateDoc(doc(db('B'),R),{mensajes:arrayUnion(msj('B','pingüinos',{a:true})),estado:'adivinada',acierto:'pinguino',adivinadaPor:'B',terminadaEn:serverTimestamp()}));
  await no('A ya no dibuja en la ronda terminada', trazo('A',2));
  await ok('B sigue conversando en la ronda terminada', updateDoc(doc(db('B'),R),{mensajes:arrayUnion(msj('B','¡otra!'))}));
  await no('B no marca otro acierto en la ronda terminada', updateDoc(doc(db('B'),R),{mensajes:arrayUnion(msj('B','pinguino',{a:true}))}));
  await no('B no cobra 20', cobrar('B',1,20,hay+20));
  await no('B no cobra en un lugar 4', cobrar('B',4,6,hay+6));
  await ok('B gana 6', cobrar('B',1,6,hay+6));
  await no('B no cobra dos veces', cobrar('B',2,6,hay+12));
  await ok('A (que dibujó) también gana 6', cobrar('A',1,6,hay+12));
  await ok('B empieza a dibujar', ronda('B','r2'));
  await ok('A se rinde', updateDoc(doc(db('A'),'couples/c1/dibujos/r2'),{estado:'rendida',terminadaEn:serverTimestamp()}));
  await no('A no cobra una ronda rendida', cobrar('A',2,6,hay+18,hoy,'r2'));
  await ok('A empieza otra', ronda('A','r3'));
  await no('A no la marca como rendida', updateDoc(doc(db('A'),'couples/c1/dibujos/r3'),{estado:'rendida',terminadaEn:serverTimestamp()}));
  await ok('A la termina', updateDoc(doc(db('A'),'couples/c1/dibujos/r3'),{estado:'cancelada',terminadaEn:serverTimestamp()}));
  // Partidas de varios dibujos.
  await ok('A empieza una partida de 6 dibujos', ronda('A','r4',{partida:'p1',numero:1,total:6}));
  await no('A no empieza el dibujo 7 de 6', ronda('A','r5',{partida:'p1',numero:7,total:6}));
  await no('A no hace una partida de 1 dibujo', ronda('A','r5',{partida:'p1',numero:1,total:1}));
  await no('A no hace una partida de 50 dibujos', ronda('A','r5',{partida:'p1',numero:1,total:50}));
  await no('A no pone el número como texto', ronda('A','r5',{partida:'p1',numero:'2',total:6}));
  // Un minuto por dibujo.
  await ok('A empieza un dibujo con 1 minuto', ronda('A','r6',{partida:'p1',numero:2,total:6,limite:60}));
  await no('A no se pone 5 minutos', ronda('A','r9',{partida:'p1',numero:3,total:6,limite:300}));
  await no('B no corta el minuto antes de tiempo', updateDoc(doc(db('B'),'couples/c1/dibujos/r6'),{estado:'agotada',terminadaEn:serverTimestamp()}));
  await ok('B todavía adivina a tiempo', updateDoc(doc(db('B'),'couples/c1/dibujos/r6'),{mensajes:arrayUnion(msj('B','pingüino',{a:true})),estado:'adivinada',acierto:'pinguino',adivinadaPor:'B',terminadaEn:serverTimestamp()}));
  const { Timestamp } = await import('firebase/firestore');
  const hace = (s) => Timestamp.fromMillis(Date.now() - s*1000);
  await env.withSecurityRulesDisabled(async (c) => {
    const base = {dibuja:'A',palabra:'Pingüino',clave:'pinguino',estado:'dibujando',mensajes:[],borradoHasta:0,partida:'p1',total:6,limite:60};
    await setDoc(doc(c.firestore(),'couples/c1/dibujos/r7'),{...base,numero:3,creadaEn:hace(62)});
    await setDoc(doc(c.firestore(),'couples/c1/dibujos/r8'),{...base,numero:4,creadaEn:hace(90)});
  });
  await ok('B cierra el dibujo cuando se acaba el minuto', updateDoc(doc(db('B'),'couples/c1/dibujos/r7'),{estado:'agotada',terminadaEn:serverTimestamp()}));
  await no('nadie lo vuelve a cerrar', updateDoc(doc(db('A'),'couples/c1/dibujos/r7'),{estado:'agotada',terminadaEn:serverTimestamp()}));
  await no('B no adivina pasado el minuto', updateDoc(doc(db('B'),'couples/c1/dibujos/r8'),{mensajes:arrayUnion(msj('B','pingüino',{a:true})),estado:'adivinada',acierto:'pinguino',adivinadaPor:'B',terminadaEn:serverTimestamp()}));
  await no('B no lo marca agotado con otros cambios', updateDoc(doc(db('B'),'couples/c1/dibujos/r8'),{estado:'agotada',terminadaEn:serverTimestamp(),borradoHasta:2}));
  await ok('A (que dibuja) también puede cerrarlo', updateDoc(doc(db('A'),'couples/c1/dibujos/r8'),{estado:'agotada',terminadaEn:serverTimestamp()}));
}
// Juegos juntos: fotos, memorama, rompecabezas y sudoku.
{
  const h = new Date();
  const hoy = `${h.getFullYear()}-${String(h.getMonth()+1).padStart(2,'0')}-${String(h.getDate()).padStart(2,'0')}`;
  await ok('A sube una foto para jugar', setDoc(doc(db('A'),'couples/c1/fotosJuegos/f1'),{por:'A',jpg:'abc',creadaEn:serverTimestamp()}));
  await no('A no sube una foto a nombre de B', setDoc(doc(db('A'),'couples/c1/fotosJuegos/f2'),{por:'B',jpg:'abc',creadaEn:serverTimestamp()}));
  await no('A no sube una foto gigante', setDoc(doc(db('A'),'couples/c1/fotosJuegos/f2'),{por:'A',jpg:'x'.repeat(200001),creadaEn:serverTimestamp()}));
  await no('C no ve las fotos', getDoc(doc(db('C'),'couples/c1/fotosJuegos/f1')));
  await no('B no borra la foto de A', deleteDoc(doc(db('B'),'couples/c1/fotosJuegos/f1')));
  await ok('A borra su foto', deleteDoc(doc(db('A'),'couples/c1/fotosJuegos/f1')));

  // Memorama: cartas 0-7 y 8-15 son las mismas.
  const cartas = [...Array(8).keys(), ...Array(8).keys()].map(i => 'sticker_' + i);
  const M = 'couples/c1/memoramas/m1';
  await ok('A empieza un memorama', setDoc(doc(db('A'),M),{por:'A',cartas,turno:'A',abiertas:[],parejas:{},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('B no voltea en el turno de A', updateDoc(doc(db('B'),M),{abiertas:[0]}));
  await ok('A voltea una', updateDoc(doc(db('A'),M),{abiertas:[0]}));
  await ok('A voltea otra (no es pareja)', updateDoc(doc(db('A'),M),{abiertas:[0,1]}));
  await no('A no voltea una tercera', updateDoc(doc(db('A'),M),{abiertas:[0,1,2]}));
  await no('no se quedan con cartas que no son pareja', updateDoc(doc(db('A'),M),{abiertas:[],'parejas.0':'A','parejas.1':'A'}));
  await no('A no sigue si falló', updateDoc(doc(db('A'),M),{abiertas:[],turno:'A'}));
  await ok('B cierra las cartas y le toca', updateDoc(doc(db('B'),M),{abiertas:[],turno:'B'}));
  await ok('B voltea 2', updateDoc(doc(db('B'),M),{abiertas:[2]}));
  await ok('B voltea 10', updateDoc(doc(db('B'),M),{abiertas:[2,10]}));
  await no('B no se las da a A', updateDoc(doc(db('B'),M),{abiertas:[],'parejas.2':'A','parejas.10':'A'}));
  await ok('B se queda la pareja', updateDoc(doc(db('B'),M),{abiertas:[],'parejas.2':'B','parejas.10':'B'}));
  await no('B no voltea una encontrada', updateDoc(doc(db('B'),M),{abiertas:[2]}));
  await no('A no cobra un memorama sin terminar', updateDoc(doc(db('A'),M),{'cobros.A':'x'}));

  // Rompecabezas.
  const R = 'couples/c1/rompecabezas/r1';
  await ok('A hace uno de 6 × 6', setDoc(doc(db('A'),'couples/c1/rompecabezas/r6'),{por:'A',foto:'x',lado:6,orden:[...Array(36).keys()].reverse(),turno:'A',movs:0,estado:'jugando',creadaEn:serverTimestamp()}));
  await ok('A empieza un rompecabezas', setDoc(doc(db('A'),R),{por:'A',foto:'asset:assets/images/inicio_cielo.png',lado:3,orden:[1,2,0,4,5,3,7,8,6],turno:'A',movs:0,estado:'jugando',creadaEn:serverTimestamp()}));
  await no('A no hace uno de 7 × 7', setDoc(doc(db('A'),'couples/c1/rompecabezas/r0'),{por:'A',foto:'x',lado:7,orden:[...Array(49).keys()],turno:'A',movs:0,estado:'jugando',creadaEn:serverTimestamp()}));
  await no('B no mueve en el turno de A', updateDoc(doc(db('B'),R),{orden:[2,1,0,4,5,3,7,8,6],turno:'A',movs:1}));
  await no('A no se inventa piezas', updateDoc(doc(db('A'),R),{orden:[0,0,0,4,5,3,7,8,6],turno:'B',movs:1}));
  await ok('A cambia dos piezas', updateDoc(doc(db('A'),R),{orden:[2,1,0,4,5,3,7,8,6],turno:'B',movs:1}));
  await ok('B termina el rompecabezas', updateDoc(doc(db('B'),R),{orden:[0,1,2,3,4,5,6,7,8],turno:'B',movs:2,estado:'terminada',terminadaEn:serverTimestamp()}));
  const hay = (await getDoc(doc(db('A'),'couples/c1/casita/estado'))).data()?.pescaditos ?? 0;
  const cobrar = (u, tipo, slot, cantidad, total, partida, extra={}, col='rompecabezas') => {
    const d = db(u); const b = writeBatch(d); const id = `${tipo}_${hoy}_${u}_${slot}`;
    b.set(doc(d,'couples/c1/casitaMovs',id), {uid:u, creadoEn:serverTimestamp(), tipo, cantidad, ref:hoy, slot, ...(partida?{partida}:{}), ...extra});
    b.set(doc(d,'couples/c1/casita/estado'), {pescaditos:total, ultimoMov:id}, {merge:true});
    if (partida) b.update(doc(d,'couples/c1/'+col,partida), {[`cobros.${u}`]:id});
    return b.commit();
  };
  await no('A no cobra 30 por el rompecabezas', cobrar('A','rompe',1,30,hay+30,'r1'));
  await ok('A gana 8 por el rompecabezas', cobrar('A','rompe',1,8,hay+8,'r1'));
  await no('A no cobra el rompecabezas dos veces', cobrar('A','rompe',2,8,hay+16,'r1'));
  await ok('B también gana 8', cobrar('B','rompe',1,8,hay+16,'r1'));
  await ok('A gana 12 por un sudoku difícil', cobrar('A','sudoku',1,12,hay+28,null,{nivel:'dificil'}));
  await no('A no cobra 15 por un sudoku fácil', cobrar('A','sudoku',2,15,hay+43,null,{nivel:'facil'}));
  await no('A no cobra un sudoku en un lugar 4', cobrar('A','sudoku',4,5,hay+33,null,{nivel:'facil'}));


  // Teléfono descompuesto.
  const T = 'couples/c1/telefonos/t1';
  const traz = [{p:[1,2,3,4],c:0,g:14}];
  const turno = (u, n, pasos, extra={}) => {
    const d = db(u); const b = writeBatch(d);
    for (const [cadena, paso, val] of pasos) {
      b.set(doc(d,T+'/pasos/'+cadena+'_'+paso), {cadena, n:paso, por:u, ...(paso==1||paso==3 ? {trazos:val} : {texto:val})});
    }
    b.update(doc(d,T), {[`progreso.${u}`]:n, ...extra});
    return b.commit();
  };
  await ok('A empieza un teléfono', setDoc(doc(db('A'),T),{por:'A',progreso:{},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('A no sube su progreso sin pasos', updateDoc(doc(db('A'),T),{'progreso.A':1}));
  await no('A no escribe en la cadena de B', turno('A',1,[['B',0,'hola'],['B',1,traz]]));
  await ok('A escribe y dibuja su frase', turno('A',1,[['A',0,'Un gato astronauta'],['A',1,traz]]));
  await no('A no sigue antes que B', turno('A',2,[['B',2,'un perro']]));
  await no('B no adivina antes de dibujar lo suyo', turno('B',1,[['A',2,'un perro']]));
  await no('B no escribe una frase larguísima', turno('B',1,[['B',0,'x'.repeat(81)],['B',1,traz]]));
  await ok('B escribe y dibuja su frase', turno('B',1,[['B',0,'Un pulpo'],['B',1,traz]]));
  await no('nadie cambia un paso ya hecho', setDoc(doc(db('A'),T+'/pasos/A_0'),{cadena:'A',n:0,por:'A',texto:'otra'}));
  await ok('A adivina el dibujo de B', turno('A',2,[['B',2,'Un calamar']]));
  await ok('B adivina el dibujo de A', turno('B',2,[['A',2,'Un perro en la luna']]));
  await ok('A dibuja lo que B creyó', turno('A',3,[['A',3,traz]]));
  await ok('B dibuja lo que A creyó', turno('B',3,[['B',3,traz]]));
  await ok('A vuelve a adivinar', turno('A',4,[['B',4,'Un fantasma']]));
  await no('B no termina sin cerrar la partida', turno('B',4,[['A',4,'Una pizza']]));
  await ok('B vuelve a adivinar y termina', turno('B',4,[['A',4,'Una pizza']],{estado:'terminada',terminadaEn:serverTimestamp()}));
  await no('A no juega un quinto turno', updateDoc(doc(db('A'),T),{'progreso.A':5}));
  await ok('A gana 8 por el teléfono', cobrar('A','telefono',1,8,hay+36,'t1',{},'telefonos'));
  await no('A no cobra el teléfono dos veces', cobrar('A','telefono',2,8,hay+44,'t1',{},'telefonos'));

  // La palabra del día para dos.
  const hu = new Date().toISOString().slice(0, 10);
  const P = 'couples/c1/palabras/' + hu;
  await no('la palabra tiene 5 letras', setDoc(doc(db('A'),P),{palabra:'GATO',intentos:{A:['MIMOS']},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('A no juega por B', setDoc(doc(db('A'),P),{palabra:'GATOS',intentos:{B:['MIMOS']},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('no se empieza terminada', setDoc(doc(db('A'),P),{palabra:'GATOS',intentos:{A:['MIMOS']},estado:'terminada',creadaEn:serverTimestamp()}));
  await no('no se juega la de hace un mes', setDoc(doc(db('A'),'couples/c1/palabras/2020-01-01'),{palabra:'GATOS',intentos:{A:['MIMOS']},estado:'jugando',creadaEn:serverTimestamp()}));
  await ok('A prueba su primera palabra', setDoc(doc(db('A'),P),{palabra:'GATOS',intentos:{A:['MIMOS']},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('A no prueba dos a la vez', updateDoc(doc(db('A'),P),{'intentos.A':['MIMOS','PATOS','GANSO']}));
  await no('A no cambia un intento viejo', updateDoc(doc(db('A'),P),{'intentos.A':['NUBES','PATOS']}));
  await no('A no prueba algo que no es palabra', updateDoc(doc(db('A'),P),{'intentos.A':['MIMOS','ab1']}));
  await no('A no toca los intentos de B', updateDoc(doc(db('A'),P),{'intentos.B':['PATOS']}));
  await no('A no cambia la palabra', updateDoc(doc(db('A'),P),{palabra:'MIMOS'}));
  await ok('A la adivina', updateDoc(doc(db('A'),P),{'intentos.A':['MIMOS','GATOS']}));
  await no('A no sigue después de adivinarla', updateDoc(doc(db('A'),P),{'intentos.A':['MIMOS','GATOS','PATOS']}));
  await ok('B prueba con la Ñ', updateDoc(doc(db('B'),P),{'intentos.B':['NIÑOS']}));
  await no('B no la deja abierta al terminar', updateDoc(doc(db('B'),P),{'intentos.B':['NIÑOS','GATOS']}));
  await no('A no cobra antes de que terminen', cobrar('A','palabra',1,8,hay+44,hu,{},'palabras'));
  await ok('B la adivina y terminan', updateDoc(doc(db('B'),P),{'intentos.B':['NIÑOS','GATOS'],estado:'terminada',terminadaEn:serverTimestamp()}));
  await ok('A gana 8 por la palabra', cobrar('A','palabra',1,8,hay+44,hu,{},'palabras'));
  await no('A no la cobra dos veces', cobrar('A','palabra',2,8,hay+52,hu,{},'palabras'));
  const P2 = 'couples/c1/palabras/' + new Date(Date.now() + 86400000).toISOString().slice(0, 10);
  await ok('A empieza la de mañana', setDoc(doc(db('A'),P2),{palabra:'NUBES',intentos:{A:['AAAAA']},estado:'jugando',creadaEn:serverTimestamp()}));
  for (let i = 2; i <= 6; i++) {
    await ok(`A prueba el intento ${i}`, updateDoc(doc(db('A'),P2),{'intentos.A':Array(i).fill('AAAAA')}));
  }
  await no('A no tiene un séptimo intento', updateDoc(doc(db('A'),P2),{'intentos.A':Array(7).fill('AAAAA')}));

  // Dos verdades y una mentira.
  const V = 'couples/c1/verdades/v1';
  const frases = ['Me gusta el mango', 'Nunca vi la nieve', 'Tengo tres hermanos'];
  await no('A no escribe a nombre de B', setDoc(doc(db('A'),V),{de:'B',frases,mentira:1,estado:'esperando',creadaEn:serverTimestamp()}));
  await no('son tres frases', setDoc(doc(db('A'),V),{de:'A',frases:frases.slice(0,2),mentira:1,estado:'esperando',creadaEn:serverTimestamp()}));
  await no('la mentira es una de las tres', setDoc(doc(db('A'),V),{de:'A',frases,mentira:3,estado:'esperando',creadaEn:serverTimestamp()}));
  await no('sin frases vacías', setDoc(doc(db('A'),V),{de:'A',frases:['a','','c'],mentira:0,estado:'esperando',creadaEn:serverTimestamp()}));
  await ok('A escribe dos verdades y una mentira', setDoc(doc(db('A'),V),{de:'A',frases,mentira:1,estado:'esperando',creadaEn:serverTimestamp()}));
  await no('C no las ve', getDoc(doc(db('C'),V)));
  await no('A no adivina las suyas', updateDoc(doc(db('A'),V),{respuesta:1,estado:'terminada',respondidaEn:serverTimestamp()}));
  await no('B no cambia la mentira', updateDoc(doc(db('B'),V),{mentira:0}));
  await no('B no elige una cuarta', updateDoc(doc(db('B'),V),{respuesta:5,estado:'terminada',respondidaEn:serverTimestamp()}));
  await ok('B elige cuál es la mentira', updateDoc(doc(db('B'),V),{respuesta:1,estado:'terminada',respondidaEn:serverTimestamp()}));
  await no('B no cambia su respuesta', updateDoc(doc(db('B'),V),{respuesta:2}));
  await ok('B gana 8', cobrar('B','verdades',1,8,hay+52,'v1',{},'verdades'));
  await ok('A también gana 8', cobrar('A','verdades',1,8,hay+60,'v1',{},'verdades'));

  // Responde rápido.
  const Q = 'couples/c1/rapido/q1';
  const cinco = ['fresa','sofá','Michi','pan','Japón'];
  await no('A no empieza a nombre de B', setDoc(doc(db('A'),Q),{por:'B',categorias:[0,1,2,3,4],respuestas:{},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('son 5 categorías', setDoc(doc(db('A'),Q),{por:'A',categorias:[0,1,2],respuestas:{},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('no se empieza con respuestas', setDoc(doc(db('A'),Q),{por:'A',categorias:[0,1,2,3,4],respuestas:{A:cinco},estado:'jugando',creadaEn:serverTimestamp()}));
  await ok('A empieza responde rápido', setDoc(doc(db('A'),Q),{por:'A',categorias:[0,1,2,3,4],respuestas:{},estado:'jugando',creadaEn:serverTimestamp()}));
  await no('A no responde por B', updateDoc(doc(db('A'),Q),{'respuestas.B':cinco}));
  await no('A no termina la partida solo', updateDoc(doc(db('A'),Q),{'respuestas.A':cinco,estado:'terminada'}));
  await no('son 5 respuestas', updateDoc(doc(db('A'),Q),{'respuestas.A':cinco.slice(0,4)}));
  await no('sin respuestas larguísimas', updateDoc(doc(db('A'),Q),{'respuestas.A':['x'.repeat(41),'','','','']}));
  await ok('A responde', updateDoc(doc(db('A'),Q),{'respuestas.A':cinco}));
  await no('A no responde dos veces', updateDoc(doc(db('A'),Q),{'respuestas.A':['a','b','c','d','e']}));
  await no('A no cobra antes de que B responda', cobrar('A','rapido',1,8,hay+68,'q1',{},'rapido'));
  await no('B no deja la partida abierta al responder', updateDoc(doc(db('B'),Q),{'respuestas.B':cinco}));
  await ok('B responde y termina', updateDoc(doc(db('B'),Q),{'respuestas.B':['fresa','','','',''],estado:'terminada'}));
  await ok('A gana 8 por responde rápido', cobrar('A','rapido',1,8,hay+68,'q1',{},'rapido'));
  await no('A no lo cobra dos veces', cobrar('A','rapido',2,8,hay+76,'q1',{},'rapido'));
  await ok('B gana 8', cobrar('B','rapido',1,8,hay+76,'q1',{},'rapido'));

  // Cuatro en línea.
  const K = 'couples/c1/cuatro/k1';
  const altos = (...a) => a;
  await no('no se empieza con jugadas', setDoc(doc(db('A'),K),{por:'A',jugadas:[3],alturas:[0,0,0,1,0,0,0],estado:'jugando',creadaEn:serverTimestamp()}));
  await ok('A empieza cuatro en línea', setDoc(doc(db('A'),K),{por:'A',jugadas:[],alturas:[0,0,0,0,0,0,0],estado:'jugando',creadaEn:serverTimestamp()}));
  await no('B no juega primero', updateDoc(doc(db('B'),K),{jugadas:[3],alturas:altos(0,0,0,1,0,0,0)}));
  await no('A no juega fuera del tablero', updateDoc(doc(db('A'),K),{jugadas:[7],alturas:altos(0,0,0,0,0,0,0)}));
  await no('A no miente con las alturas', updateDoc(doc(db('A'),K),{jugadas:[3],alturas:altos(0,0,0,2,0,0,0)}));
  await no('A no juega dos a la vez', updateDoc(doc(db('A'),K),{jugadas:[3,3],alturas:altos(0,0,0,2,0,0,0)}));
  await ok('A suelta su gatito', updateDoc(doc(db('A'),K),{jugadas:[3],alturas:altos(0,0,0,1,0,0,0)}));
  await no('A no juega otra vez seguida', updateDoc(doc(db('A'),K),{jugadas:[3,4],alturas:altos(0,0,0,1,1,0,0)}));
  await no('B no cambia la jugada de A', updateDoc(doc(db('B'),K),{jugadas:[2,4],alturas:altos(0,0,1,0,1,0,0)}));
  await no('B no se declara ganador sin jugar', updateDoc(doc(db('B'),K),{estado:'terminada',ganador:'B'}));
  await no('B no reordena las jugadas', updateDoc(doc(db('B'),K),{jugadas:[4,3],alturas:altos(0,0,0,1,1,0,0)}));
  await ok('B suelta el suyo', updateDoc(doc(db('B'),K),{jugadas:[3,3],alturas:altos(0,0,0,2,0,0,0)}));
  await no('A no le da la victoria a B', updateDoc(doc(db('A'),K),{jugadas:[3,3,0],alturas:altos(1,0,0,2,0,0,0),estado:'terminada',ganador:'B'}));
  await no('no hay empate con el tablero vacío', updateDoc(doc(db('A'),K),{jugadas:[3,3,0],alturas:altos(1,0,0,2,0,0,0),estado:'terminada',ganador:null}));
  await no('A no cobra antes de terminar', cobrar('A','cuatro',1,8,hay+84,'k1',{},'cuatro'));
  await ok('A junta cuatro y gana', updateDoc(doc(db('A'),K),{jugadas:[3,3,0],alturas:altos(1,0,0,2,0,0,0),estado:'terminada',ganador:'A'}));
  await no('B no sigue jugando', updateDoc(doc(db('B'),K),{jugadas:[3,3,0,1],alturas:altos(1,1,0,2,0,0,0)}));
  await ok('A gana 8 por cuatro en línea', cobrar('A','cuatro',1,8,hay+84,'k1',{},'cuatro'));
  await ok('B gana 8', cobrar('B','cuatro',1,8,hay+92,'k1',{},'cuatro'));
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(),'couples/c1/cuatro/k2'),{por:'A',jugadas:[0,0,0,0,0,0],alturas:[6,0,0,0,0,0,0],estado:'jugando',creadaEn:new Date()});
  });
  await no('no se juega en una columna llena', updateDoc(doc(db('A'),'couples/c1/cuatro/k2'),{jugadas:[0,0,0,0,0,0,0],alturas:altos(7,0,0,0,0,0,0)}));

  // Escondidas del gatito bebé.
  const E = 'couples/c1/escondidas/e1';
  await no('A no lo esconde fuera de la casita', setDoc(doc(db('A'),E),{por:'A',escondite:9,bebe:'calico',intentos:[],estado:'buscando',creadaEn:serverTimestamp()}));
  await no('A no esconde a un bebé que no existe', setDoc(doc(db('A'),E),{por:'A',escondite:4,bebe:'dragon',intentos:[],estado:'buscando',creadaEn:serverTimestamp()}));
  await ok('A esconde al gatito', setDoc(doc(db('A'),E),{por:'A',escondite:4,bebe:'calico',intentos:[],estado:'buscando',creadaEn:serverTimestamp()}));
  await no('A no lo busca', updateDoc(doc(db('A'),E),{intentos:[4],estado:'terminada'}));
  await no('B no lo cambia de lugar', updateDoc(doc(db('B'),E),{escondite:0}));
  await no('B no busca dos a la vez', updateDoc(doc(db('B'),E),{intentos:[0,1],estado:'buscando'}));
  await no('B no termina sin encontrarlo', updateDoc(doc(db('B'),E),{intentos:[0],estado:'terminada'}));
  await ok('B busca en el sofá', updateDoc(doc(db('B'),E),{intentos:[0],estado:'buscando'}));
  await no('B no busca dos veces en el mismo lugar', updateDoc(doc(db('B'),E),{intentos:[0,0],estado:'buscando'}));
  await no('B no sigue buscando si ya lo encontró', updateDoc(doc(db('B'),E),{intentos:[0,4],estado:'buscando'}));
  await ok('B lo encuentra', updateDoc(doc(db('B'),E),{intentos:[0,4],estado:'terminada'}));
  await no('B no busca más', updateDoc(doc(db('B'),E),{intentos:[0,4,5],estado:'terminada'}));
  await ok('B gana 8 por las escondidas', cobrar('B','escondidas',1,8,hay+100,'e1',{},'escondidas'));
  await ok('A gana 8', cobrar('A','escondidas',1,8,hay+108,'e1',{},'escondidas'));
  const E2 = 'couples/c1/escondidas/e2';
  await ok('B lo esconde', setDoc(doc(db('B'),E2),{por:'B',escondite:8,bebe:'siames',intentos:[],estado:'buscando',creadaEn:serverTimestamp()}));
  await ok('A busca una vez', updateDoc(doc(db('A'),E2),{intentos:[0],estado:'buscando'}));
  await no('A no cambia dónde buscó antes', updateDoc(doc(db('A'),E2),{intentos:[2,1],estado:'buscando'}));
  await ok('A busca otra vez', updateDoc(doc(db('A'),E2),{intentos:[0,1],estado:'buscando'}));
  await no('A no tiene un cuarto intento', updateDoc(doc(db('A'),E2),{intentos:[0,1,2],estado:'buscando'}));
  await ok('al tercer intento se termina', updateDoc(doc(db('A'),E2),{intentos:[0,1,2],estado:'terminada'}));
  // Que las pruebas de abajo sigan contando desde lo de antes.
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(),'couples/c1/casita/estado'),{pescaditos:hay+36},{merge:true});
  });
  await ok('B guarda el teléfono en favoritas', updateDoc(doc(db('B'),T),{favorita:true}));
  await no('B no cambia otra cosa al guardar', updateDoc(doc(db('B'),T),{favorita:false,por:'B'}));
  // Chat del teléfono.
  const { arrayUnion } = await import('firebase/firestore');
  const tmsj = (u, t, extra={}) => ({u, t, en: Date.now(), ...extra});
  await ok('A escribe en el chat del teléfono', updateDoc(doc(db('A'),T),{mensajes:arrayUnion(tmsj('A','¡Ya te toca!'))}));
  await ok('B le contesta', updateDoc(doc(db('B'),T),{mensajes:arrayUnion(tmsj('B','Ya voy'))}));
  await no('B no escribe a nombre de A', updateDoc(doc(db('B'),T),{mensajes:arrayUnion(tmsj('A','x'))}));
  await no('B no escribe un mensaje larguísimo', updateDoc(doc(db('B'),T),{mensajes:arrayUnion(tmsj('B','x'.repeat(121)))}));
  await no('B no mete otros datos al mensaje', updateDoc(doc(db('B'),T),{mensajes:arrayUnion(tmsj('B','hola',{a:true}))}));
  await no('B no borra el chat', updateDoc(doc(db('B'),T),{mensajes:[]}));
  await no('B no escribe y cambia el progreso a la vez', updateDoc(doc(db('B'),T),{mensajes:arrayUnion(tmsj('B','hey')),'progreso.B':5}));
  await no('C no escribe en el chat', updateDoc(doc(db('C'),T),{mensajes:arrayUnion(tmsj('C','hola'))}));

  // Teléfono descompuesto versión nueva (4 pasos).
  const T2 = 'couples/c1/telefonos/tn1';
  const nuevoTurno = (u, cadena, paso, data, extra={}) => {
    const d = db(u); const b = writeBatch(d);
    b.set(doc(d,T2+'/pasos/'+cadena+'_'+paso), {cadena, n:paso, por:u, ...data});
    b.update(doc(d,T2), {[`progreso.${u}`]:paso+1, ...extra});
    return b.commit();
  };
  await ok('A empieza un teléfono nuevo', setDoc(doc(db('A'),T2),{por:'A',progreso:{},estado:'jugando',creadaEn:serverTimestamp(),version:2}));
  await no('A no empieza un teléfono con versión rara', setDoc(doc(db('A'),'couples/c1/telefonos/tn2'),{por:'A',progreso:{},estado:'jugando',creadaEn:serverTimestamp(),version:4}));
  await no('A no escribe la frase de B en su turno', nuevoTurno('A','B',0,{texto:'x'}));
  await ok('A escribe su frase nueva', nuevoTurno('A','A',0,{texto:'Un gato'}));
  await no('A no dibuja antes de que B escriba', nuevoTurno('A','B',1,{trazos:traz}));
  await ok('B escribe su frase nueva', nuevoTurno('B','B',0,{texto:'Un pulpo'}));
  await ok('A dibuja la frase de B', nuevoTurno('A','B',1,{trazos:traz}));
  await ok('B dibuja la frase de A', nuevoTurno('B','A',1,{trazos:traz}));
  await no('A no describe sin la palabra', nuevoTurno('A','A',2,{texto:'Un calamar'}));
  await ok('A describe con la palabra', nuevoTurno('A','A',2,{texto:'Un calamar luna',palabra:'luna'}));
  await ok('B describe con la palabra', nuevoTurno('B','B',2,{texto:'Un pulpo luna',palabra:'luna'}));
  await no('A no dibuja su cadena en el último turno', nuevoTurno('A','A',3,{trazos:traz}));
  await ok('A dibuja la descripción de B', nuevoTurno('A','B',3,{trazos:traz}));
  await no('B no termina sin cerrar la partida', nuevoTurno('B','A',3,{trazos:traz}));
  await ok('B dibuja la descripción de A y termina', nuevoTurno('B','A',3,{trazos:traz},{estado:'terminada',terminadaEn:serverTimestamp()}));
  await ok('A vota el paso más loco de su cadena', updateDoc(doc(db('A'),T2),{'corazones.A_A':2}));
  await no('A no vota dos pasos de su cadena a la vez', updateDoc(doc(db('A'),T2),{'corazones.A_A':1,'corazones.A_B':2}));
  await no('A no vota por la cadena de B', updateDoc(doc(db('A'),T2),{'corazones.B_A':1}));
  await ok('A cambia su voto', updateDoc(doc(db('A'),T2),{'corazones.A_A':3}));
  await ok('B vota en su cadena', updateDoc(doc(db('B'),T2),{'corazones.B_B':1}));

  // Teléfono descompuesto versión 3 (frase secreta y retos).
  const T3 = 'couples/c1/telefonos/tv3';
  const v3Turno = (u, cadena, paso, data, extra={}) => {
    const d = db(u); const b = writeBatch(d);
    b.set(doc(d,T3+'/pasos/'+cadena+'_'+paso), {cadena, n:paso, por:u, ...data});
    b.update(doc(d,T3), {[`progreso.${u}`]:paso+1, ...extra});
    return b.commit();
  };
  await ok('A empieza un teléfono v3', setDoc(doc(db('A'),T3),{por:'A',progreso:{},estado:'jugando',creadaEn:serverTimestamp(),version:3}));
  await no('A no empieza un teléfono con versión 4', setDoc(doc(db('A'),'couples/c1/telefonos/tn4'),{por:'A',progreso:{},estado:'jugando',creadaEn:serverTimestamp(),version:4}));
  await no('A no escribe texto en el paso 0 de v3', v3Turno('A','A',0,{texto:'Un gato'}));
  await no('A no dibuja en v3 sin la frase secreta', v3Turno('A','A',0,{trazos:traz}));
  await no('A no usa un reto que no existe', v3Turno('A','A',0,{trazos:traz,frase:'Un gato',reto:'volar'}));
  await ok('A dibuja su frase secreta con reto', v3Turno('A','A',0,{trazos:traz,frase:'Un gato',reto:'aCiegas'}));
  await ok('B dibuja su frase secreta', v3Turno('B','B',0,{trazos:traz,frase:'Un pulpo'}));
  await no('B no dibuja en el paso 1 de v3', v3Turno('B','A',1,{trazos:traz}));
  await no('A no describe sin la palabra obligatoria', v3Turno('A','B',1,{texto:'Un calamar'}));
  await no('A no describe con una palabra larguísima', v3Turno('A','B',1,{texto:'Un calamar',palabra:'x'.repeat(21)}));
  await ok('A describe el dibujo de B', v3Turno('A','B',1,{texto:'Un calamar luna',palabra:'luna'}));
  await ok('B describe el dibujo de A', v3Turno('B','A',1,{texto:'Un pulpo luna',palabra:'luna'}));
  await no('A no guarda una frase en el dibujo del paso 2', v3Turno('A','A',2,{trazos:traz,frase:'otra'}));
  await ok('A dibuja la descripción con reto rápido', v3Turno('A','A',2,{trazos:traz,reto:'rapido'}));
  await ok('B dibuja la descripción', v3Turno('B','B',2,{trazos:traz}));
  await no('A no pone palabra en el texto final de v3', v3Turno('A','B',3,{texto:'Un pez',palabra:'luna'}));
  await no('B no termina sin cerrar la partida', v3Turno('B','A',3,{texto:'Un pulpo'},{estado:'terminada',terminadaEn:serverTimestamp()}));
  await ok('B escribe su texto final sin cerrar', v3Turno('B','A',3,{texto:'Un pulpo'}));
  await ok('A escribe el último texto y termina', v3Turno('A','B',3,{texto:'Un pez'},{estado:'terminada',terminadaEn:serverTimestamp()}));

  // Racha de días jugando juntos.
  const f = (d) => `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`;
  const dias = (n) => f(new Date(h.getTime() + n*86400000));
  const RJ = (d) => 'couples/c1/rachaJuegos/'+d;
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), RJ(dias(-1))), {dias:2, ayer:dias(-2), creadoEn:serverTimestamp()});
  });
  await no('C no anota la racha', setDoc(doc(db('C'),RJ(hoy)),{dias:3,ayer:dias(-1),creadoEn:serverTimestamp()}));
  await no('A no se inventa más días', setDoc(doc(db('A'),RJ(hoy)),{dias:9,ayer:dias(-1),creadoEn:serverTimestamp()}));
  await no('A no pone un ayer que no es ayer', setDoc(doc(db('A'),RJ(hoy)),{dias:3,ayer:dias(-3),creadoEn:serverTimestamp()}));
  await no('B no anota un día que no jugó', setDoc(doc(db('B'),RJ(dias(1))),{dias:1,ayer:hoy,creadoEn:serverTimestamp()}));
  const racha = (u, n, premio, total) => {
    const d = db(u); const b = writeBatch(d);
    b.set(doc(d,RJ(hoy)), {dias:n, ayer:dias(-1), creadoEn:serverTimestamp()});
    if (premio) {
      const id = 'rachajuegos_'+hoy;
      b.set(doc(d,'couples/c1/casitaMovs',id), {uid:u, creadoEn:serverTimestamp(), tipo:'rachajuegos', cantidad:premio, ref:hoy});
      b.set(doc(d,'couples/c1/casita/estado'), {pescaditos:total, ultimoMov:id}, {merge:true});
    }
    return b.commit();
  };
  await no('A no cobra 50 por 3 días', racha('A',3,50,hay+86));
  await ok('A llega a 3 días y gana 10', racha('A',3,10,hay+46));
  await no('nadie cambia el día anotado', updateDoc(doc(db('A'),RJ(hoy)),{dias:4}));
  // Sudoku en pareja: un tablero para los dos.
  const hs = (await getDoc(doc(db('A'),'couples/c1/casita/estado'))).data()?.pescaditos ?? 0;
  const S = 'couples/c1/sudokus/s1';
  const sol = [...Array(81).keys()].map(i => i % 9 + 1);
  const ini = sol.map((v, i) => i < 2 ? 0 : v);
  const nuevoSudoku = (u, extra={}) => ({por:u,nivel:'facil',inicial:ini,solucion:sol,valores:ini,de:{},errores:0,sugerencias:3,estado:'jugando',creadaEn:serverTimestamp(),...extra});
  await no('A no empieza un sudoku a nombre de B', setDoc(doc(db('A'),S),nuevoSudoku('B')));
  await no('A no empieza un sudoku ya lleno', setDoc(doc(db('A'),S),nuevoSudoku('A',{valores:sol})));
  await no('C no empieza un sudoku de la pareja', setDoc(doc(db('C'),S),nuevoSudoku('C')));
  await ok('A empieza un sudoku en pareja', setDoc(doc(db('A'),S),nuevoSudoku('A')));
  const con = (cambios) => [...ini].map((v, i) => i in cambios ? cambios[i] : v);
  await no('A no se pone un número a nombre de B', updateDoc(doc(db('A'),S),{valores:con({0:1}),'de.0':'B'}));
  await no('A no termina un sudoku incompleto', updateDoc(doc(db('A'),S),{valores:con({0:1}),'de.0':'A',estado:'terminada',terminadaEn:serverTimestamp()}));
  await ok('B se equivoca (cuenta un error)', updateDoc(doc(db('B'),S),{valores:con({0:5}),errores:1}));
  await no('B no se salta errores', updateDoc(doc(db('B'),S),{errores:0}));
  await no('B no pierde con 1 error', updateDoc(doc(db('B'),S),{estado:'perdida',terminadaEn:serverTimestamp()}));
  await ok('B lo borra', updateDoc(doc(db('B'),S),{valores:ini}));
  await ok('B pone uno bien', updateDoc(doc(db('B'),S),{valores:con({0:1}),'de.0':'B'}));
  await no('A no le quita el número a B', updateDoc(doc(db('A'),S),{'de.0':'A'}));
  await no('A no cobra un sudoku sin terminar', cobrar('A','sudoku',2,5,hs+5,'s1',{nivel:'facil'},'sudokus'));
  await ok('A pide una sugerencia y lo terminan', updateDoc(doc(db('A'),S),{valores:sol,'de.1':'A',sugerencias:2,estado:'terminada',terminadaEn:serverTimestamp()}));
  await no('A no juega en un sudoku terminado', updateDoc(doc(db('A'),S),{valores:ini}));
  await no('A no cobra 15 por un sudoku fácil en pareja', cobrar('A','sudoku',2,15,hs+15,'s1',{nivel:'experto'},'sudokus'));
  await ok('A gana 5 por el sudoku en pareja', cobrar('A','sudoku',2,5,hs+5,'s1',{nivel:'facil'},'sudokus'));
  await no('A no lo cobra dos veces', cobrar('A','sudoku',3,5,hs+10,'s1',{nivel:'facil'},'sudokus'));
  await ok('B también gana 5', cobrar('B','sudoku',1,5,hs+10,'s1',{nivel:'facil'},'sudokus'));
}
await ok('A se desvincula de B', unlink('A','B','c1'));
await ok('B ya no tiene pareja', getDoc(doc(db('B'),'users','B')).then(s=>{ if(s.data().coupleId!==null) throw new Error('coupleId='+s.data().coupleId); }));
await no('A ya no lee el perfil de B', getDoc(doc(db('A'),'users','B')));
await no('B no edita la pareja terminada', updateDoc(doc(db('B'),'couples','c1'),{startDate:serverTimestamp()}));
await no('B no reabre la pareja sin volver a apuntar a ella', updateDoc(doc(db('B'),'couples','c1'),{endedAt:null}));
await ok('A busca sus parejas anteriores', getDocs(query(collection(db('A'),'couples'),where('members','array-contains','A'))));
await no('C no busca las parejas de A', getDocs(query(collection(db('C'),'couples'),where('members','array-contains','A'))));
await no('C no reabre la pareja de A y B', reopen('C','B','c1'));
await ok('B vuelve a vincularse con A y recupera todo', reopen('B','A','c1'));
await ok('A vuelve a ver su carta… y su ánimo', getDoc(doc(db('A'),'couples/c1/moods/A')));
await ok('A se desvincula otra vez', unlink('A','B','c1'));
await ok('A puede vincularse con C', link('A','C','c3'));
await no('B no puede reabrir con A mientras A está con C', reopen('B','A','c1'));
await env.cleanup();
