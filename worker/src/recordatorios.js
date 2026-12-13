// Recordatorios de las notas (los revisa el Cron Trigger cada minuto).
//
// Una nota con recordatorio guarda:
//   recordatorio      la fecha y hora elegida (se queda para mostrarla),
//   recordatorioPara  "yo" | "pareja" | "ambos" (solo en notas privadas),
//   avisarEn          igual a `recordatorio` mientras falta avisar.
// Cuando llega la hora, el Worker borra `avisarEn` (así no se repite) y
// manda la notificación:
//   - nota de los dos (couples/{c}/notes): a los dos,
//   - nota privada (users/{uid}/privateNotes): a quien eligió su dueño.
// Una nota privada que se compartió no avisa: ya avisa su copia compartida.
//
// También avisa las cartas guardadas para una fiesta (couples/{c}/letters,
// con `fiesta` y `avisarEn`): ese día, a quien la recibe, que ya la puede
// abrir. Si ya la abrió, no se avisa.
//
// Y las cápsulas del tiempo (couples/{c}/capsulas, `avisarEn` = el día que
// se abren): a los dos, que ya pueden abrirla juntos.
//
// Y los planes del calendario (couples/{c}/planes, `avisarEn` = una hora
// antes, o las 9 del día si es de todo el día): a los dos.
//
// También el huerto de la casita (couples/{c}/casita/estado, con
// `avisarCosecha`): cuando una semilla cumple sus dos días, avisa a los dos
// y reprograma el campo para la siguiente cosecha futura (o lo borra).
//
// Y el pan casero (la misma casita/estado, con `avisarPan`): cuando la masa
// que amasaron termina de crecer, avisa a los dos que ya se puede hornear.

// Si el Worker estuvo apagado, un recordatorio de hace más de un día ya no
// se manda (solo se limpia).
const MUY_VIEJO_MS = 24 * 60 * 60 * 1000;
const POR_VUELTA = 40;

/**
 * deps:
 *   buscar(coleccion, hastaIso, limite) -> [{ path, data, updateTime }]
 *   leer(path)                           -> { data } | null
 *   limpiar(path, updateTime)            -> true si la ganó esta vuelta
 *   limpiarPan(path, updateTime)         -> lo mismo con `avisarPan`
 *   enviar(uid, { title, body, canal, nota, cuando })
 *                                        -> manda a todos los celulares de uid
 *                                           (canal "recordatorio": alarma de
 *                                           maullidos; "notas": un maullido;
 *                                           nota y cuando: ruta y hora en ms,
 *                                           para que el celular no repita la
 *                                           alarma que ya tenía programada)
 */
export async function revisarRecordatorios(deps, ahora = Date.now()) {
  const hasta = new Date(ahora).toISOString();
  const [compartidas, privadas, cartas, capsulas, casitas, planes, panes] = await Promise.all([
    deps.buscar("notes", hasta, POR_VUELTA),
    deps.buscar("privateNotes", hasta, POR_VUELTA),
    deps.buscar("letters", hasta, POR_VUELTA),
    deps.buscar("capsulas", hasta, POR_VUELTA),
    deps.buscar("casita", hasta, POR_VUELTA),
    deps.buscar("planes", hasta, POR_VUELTA),
    // "panes" es la misma casita, buscada por `avisarPan`.
    deps.buscar("panes", hasta, POR_VUELTA),
  ]);
  const resumen = { enviados: 0, revisados: 0 };
  const todas = [
    ...compartidas.map((n) => ({ ...n, privada: false })),
    ...privadas.map((n) => ({ ...n, privada: true })),
    ...cartas.map((n) => ({ ...n, carta: true })),
    ...capsulas.map((n) => ({ ...n, capsula: true })),
    ...casitas.map((n) => ({ ...n, casita: true })),
    ...planes.map((n) => ({ ...n, plan: true })),
    ...panes.map((n) => ({ ...n, pan: true })),
  ];
  await Promise.all(
    todas.map(async (nota) => {
      try {
        // Primero se espera y después se suma: con `+= await` las vueltas en
        // paralelo leían el total viejo y se pisaban.
        const n = await (nota.pan
          ? avisarPan(deps, nota, ahora)
          : nota.plan
          ? avisarPlan(deps, nota, ahora)
          : nota.casita
          ? avisarCosecha(deps, nota, ahora)
          : nota.capsula
          ? avisarCapsula(deps, nota, ahora)
          : nota.carta
          ? avisarCarta(deps, nota, ahora)
          : avisar(deps, nota, ahora));
        resumen.enviados += n;
        resumen.revisados++;
      } catch (e) {
        console.error("Recordatorio", nota.path, e.stack || e.message);
      }
    }),
  );
  return resumen;
}

// Cuándo toca la próxima cosecha futura, en milisegundos. Las semillas que
// ya están listas no cuentan: este aviso ya se dio.
function proximaCosechaMs(sembrado, ahora) {
  const dosDias = 2 * 24 * 60 * 60 * 1000;
  let menor = null;
  for (const ms of Object.values(sembrado || {})) {
    if (typeof ms !== "number") continue;
    const t = ms + dosDias;
    if (t > ahora && (menor === null || t < menor)) menor = t;
  }
  return menor;
}

async function avisarCosecha(deps, doc, ahora) {
  const partes = doc.path.split("/");
  if (
    partes.length !== 4 ||
    partes[0] !== "couples" ||
    partes[2] !== "casita" ||
    partes[3] !== "estado"
  ) {
    return 0;
  }
  const d = doc.data;
  const cuando = Date.parse(d.avisarCosecha);
  const proxima = proximaCosechaMs(d.sembrado, ahora);
  // Primero se reprograma: si dos vueltas lo ven a la vez, solo una avisa.
  if (
    !(await deps.avanzarCosecha(
      doc.path,
      proxima == null ? null : new Date(proxima).toISOString(),
      doc.updateTime,
    ))
  ) {
    return 0;
  }
  if (!(ahora - cuando <= MUY_VIEJO_MS)) return 0;
  const couple = (await deps.leer(`couples/${partes[1]}`))?.data;
  if (!couple || couple.endedAt != null) return 0;
  const members = couple.members || [];
  let enviados = 0;
  for (const uid of members) {
    enviados += await deps.enviar(uid, {
      title: "🌱 ¡Hay algo para cosechar!",
      body: "Su huerto ya tiene verduras listas. Entren a la casita a recogerlas.",
      canal: "notas",
    });
  }
  return enviados;
}

async function avisarPan(deps, doc, ahora) {
  const partes = doc.path.split("/");
  if (
    partes.length !== 4 ||
    partes[0] !== "couples" ||
    partes[2] !== "casita" ||
    partes[3] !== "estado"
  ) {
    return 0;
  }
  const cuando = Date.parse(doc.data.avisarPan);
  // Primero se limpia: si dos vueltas lo ven a la vez, solo una avisa.
  if (!(await deps.limpiarPan(doc.path, doc.updateTime))) return 0;
  if (!(ahora - cuando <= MUY_VIEJO_MS)) return 0;
  // Si ya lo hornearon (o lo tiraron), no hay nada que avisar.
  if (!doc.data.pan) return 0;
  const couple = (await deps.leer(`couples/${partes[1]}`))?.data;
  if (!couple || couple.endedAt != null) return 0;
  let enviados = 0;
  for (const uid of couple.members || []) {
    enviados += await deps.enviar(uid, {
      title: "🍞 ¡Ya creció la masa!",
      body: "El pan que amasaron está listo para el horno. Entren a la cocina a hornearlo.",
      canal: "notas",
    });
  }
  return enviados;
}

async function avisar(deps, nota, ahora) {
  const partes = nota.path.split("/");
  // Solo las rutas que conocemos (por si otra colección se llama igual).
  const esCompartida = !nota.privada && partes.length === 4 && partes[0] === "couples";
  const esPrivada = nota.privada && partes.length === 4 && partes[0] === "users";
  if (!esCompartida && !esPrivada) return 0;

  const d = nota.data;
  const cuando = Date.parse(d.avisarEn);

  // Primero se marca: si dos vueltas la ven a la vez, solo una avisa.
  if (!(await deps.limpiar(nota.path, nota.updateTime))) return 0;

  if (!(ahora - cuando <= MUY_VIEJO_MS)) return 0;
  if (esPrivada && d.sharedNoteId) return 0;

  const autor = d.authorId || (esPrivada ? partes[1] : "");
  const coupleId = esCompartida
    ? partes[1]
    : (await deps.leer(`users/${autor}`))?.data.coupleId;
  const couple = coupleId ? (await deps.leer(`couples/${coupleId}`))?.data : null;
  // Si ya se desvincularon, una nota de los dos no avisa a nadie y una
  // privada solo le llega a quien la escribió.
  const members = couple && couple.endedAt == null ? couple.members || [] : [];
  const pareja = members.includes(autor) ? members.find((m) => m !== autor) : null;

  let para;
  if (esCompartida) {
    if (!members.includes(autor)) return 0;
    para = members;
  } else {
    const quien = d.recordatorioPara || "yo";
    para =
      quien === "pareja" ? [pareja]
      : quien === "ambos" ? [autor, pareja]
      : [autor];
  }
  para = [...new Set(para.filter(Boolean))];
  if (para.length === 0) return 0;

  const nombre =
    para.some((u) => u !== autor)
      ? (await deps.leer(`users/${autor}`))?.data.name || "Tu pareja"
      : "";
  const que = deQueTrata(d);
  let enviados = 0;
  for (const uid of para) {
    const msg =
      uid === autor
        ? {
            title: "⏰ Recordatorio",
            body: esCompartida || para.length > 1 ? `De los dos: ${que}` : que,
            canal: "recordatorio",
            nota: nota.path,
            cuando,
          }
        : {
            title: "⏰ Recordatorio de tu pareja",
            body: esCompartida ? `De los dos: ${que}` : `${nombre} te recuerda: ${que}`,
            canal: "recordatorio",
            nota: nota.path,
            cuando,
          };
    enviados += await deps.enviar(uid, msg);
  }
  return enviados;
}

/** Título de la nota, o su texto, o su primer pendiente. */
export function deQueTrata(d) {
  const primero = Array.isArray(d.items)
    ? d.items.find((i) => i && !i.h && i.t)?.t || d.items[0]?.t
    : null;
  const texto = [d.title, d.text, primero].find(
    (t) => typeof t === "string" && t.trim().length > 0,
  );
  const limpio = (texto || "tu nota").trim().replace(/\s+/g, " ");
  return limpio.length > 90 ? `${limpio.slice(0, 89)}…` : limpio;
}

// Las fiestas de las cartas: emoji y nombre para el aviso.
export const FIESTAS = {
  anioNuevo: ["🎆", "Año Nuevo"],
  sanValentin: ["💘", "San Valentín"],
  anioNuevoChino: ["🧧", "Año Nuevo chino"],
  qixi: ["🌌", "Qixi 七夕"],
  navidad: ["🎄", "Navidad"],
};

async function avisarCarta(deps, carta, ahora) {
  const partes = carta.path.split("/");
  if (partes.length !== 4 || partes[0] !== "couples" || partes[2] !== "letters") return 0;
  const d = carta.data;
  const cuando = Date.parse(d.avisarEn);
  if (!(await deps.limpiar(carta.path, carta.updateTime))) return 0;
  if (!(ahora - cuando <= MUY_VIEJO_MS)) return 0;
  const fiesta = FIESTAS[d.fiesta];
  if (!fiesta || d.openedAt != null) return 0;
  const couple = (await deps.leer(`couples/${partes[1]}`))?.data;
  if (!couple || couple.endedAt != null) return 0;
  const members = couple.members || [];
  if (!members.includes(d.from) || !members.includes(d.to) || d.from === d.to) return 0;
  const nombre = (await deps.leer(`users/${d.from}`))?.data.name || "Tu pareja";
  const [emoji, que] = fiesta;
  return deps.enviar(d.to, {
    title: `${emoji} ¡Feliz ${que}!`,
    body: `Ya puedes abrir la carta que te guardó ${nombre} 💌`,
    canal: "notas",
  });
}

// El día que se abre una cápsula del tiempo: a los dos.
async function avisarCapsula(deps, capsula, ahora) {
  const partes = capsula.path.split("/");
  if (partes.length !== 4 || partes[0] !== "couples" || partes[2] !== "capsulas") return 0;
  const d = capsula.data;
  const cuando = Date.parse(d.avisarEn);
  if (!(await deps.limpiar(capsula.path, capsula.updateTime))) return 0;
  if (!(ahora - cuando <= MUY_VIEJO_MS)) return 0;
  const couple = (await deps.leer(`couples/${partes[1]}`))?.data;
  if (!couple || couple.endedAt != null) return 0;
  const members = couple.members || [];
  if (!members.includes(d.creadaPor)) return 0;
  const titulo = String(d.titulo || "su cápsula").slice(0, 60);
  let enviados = 0;
  for (const uid of members) {
    enviados += await deps.enviar(uid, {
      title: "⏳ ¡Se abrió su cápsula del tiempo!",
      body: `«${titulo}» ya se puede abrir. Ábranla juntos 💌`,
      canal: "notas",
    });
  }
  return enviados;
}

// Un plan del calendario: a los dos, una hora antes (o ese día si es de
// todo el día).
export function mensajePlan(d, avisarMs) {
  const titulo = String(d.titulo || "su plan").slice(0, 60);
  const vernos = d.tipo === "vernos";
  if (d.todoElDia) {
    return vernos
      ? { title: "💞 ¡Hoy se ven!", body: titulo }
      : { title: "📅 Hoy en su calendario", body: titulo };
  }
  const falta = Date.parse(d.en) - avisarMs;
  const pronto = falta >= 30 * 60 * 1000 ? "En una hora" : "Ya casi es la hora";
  return {
    title: vernos ? "💞 ¡Ya casi se ven!" : "📅 Su plan de hoy",
    body: `${pronto}: ${titulo}`,
  };
}

async function avisarPlan(deps, plan, ahora) {
  const partes = plan.path.split("/");
  if (partes.length !== 4 || partes[0] !== "couples" || partes[2] !== "planes") return 0;
  const d = plan.data;
  const cuando = Date.parse(d.avisarEn);
  if (!(await deps.limpiar(plan.path, plan.updateTime))) return 0;
  if (!(ahora - cuando <= MUY_VIEJO_MS)) return 0;
  const couple = (await deps.leer(`couples/${partes[1]}`))?.data;
  if (!couple || couple.endedAt != null) return 0;
  const members = couple.members || [];
  if (!members.includes(d.creadoPor)) return 0;
  const msg = { ...mensajePlan(d, cuando), canal: "notas" };
  let enviados = 0;
  for (const uid of members) enviados += await deps.enviar(uid, msg);
  return enviados;
}
