// Draws assets/portraits/old_fisherman.svg, from which tools/paint_portrait.gd makes the painting.
// Run with: node tools/draw_old_fisherman.js
const fs = require('fs');
let seed = 7;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const out = [];
const shape = (color, d, more = '') => out.push(`<path d="${d}" fill="${color}" ${more}/>`);
const line = (color, width, d) => out.push(`<path d="${d}" stroke="${color}" stroke-width="${width}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`);
const mix = (a, b, t) => '#' + [1, 3, 5].map(i => Math.max(0, Math.min(255, Math.round(parseInt(a.substr(i, 2), 16) * (1 - t) + parseInt(b.substr(i, 2), 16) * t))).toString(16).padStart(2, '0')).join('');
const at = (c, t) => { const u = 1 - t; return [0, 1].map(k => u * u * u * c[0][k] + 3 * u * u * t * c[1][k] + 3 * u * t * t * c[2][k] + t * t * t * c[3][k]); };
// Locks of hair between two guide curves. "tone" gives the colour for a place across them.
function locks(a, b, count, width, tone, from = 0, to = 1) {
	const all = [];
	for (let i = 0; i < count; i++) all.push(rnd());
	for (const t of all) {
		const c = a.map((p, k) => [0, 1].map(q => p[q] * (1 - t) + b[k][q] * t + (rnd() - 0.5) * 10));
		const start = from + rnd() * (to - from) * 0.55, end = Math.min(to, start + 0.25 + rnd() * 0.4), w = width * (0.5 + rnd());
		const left = [], right = [];
		for (let s = 0; s <= 8; s++) {
			const u = start + (end - start) * s / 8, p = at(c, u), n = at(c, u + 0.01);
			const l = Math.hypot(n[0] - p[0], n[1] - p[1]) || 1, h = w * Math.sin(Math.PI * Math.min(1, 0.12 + s / 8 * 0.88)) * 0.5;
			left.push([p[0] - (n[1] - p[1]) / l * h, p[1] + (n[0] - p[0]) / l * h]);
			right.unshift([p[0] + (n[1] - p[1]) / l * h, p[1] - (n[0] - p[0]) / l * h]);
		}
		shape(tone(t, (start + end) / 2), 'M' + left.concat(right).map(p => p.map(v => v.toFixed(1)).join(' ')).join('L') + 'Z');
	}
}

// Behind him: the dim shop, with evening light from the window on the right.
out.push('<defs><linearGradient id="room" x1="0" y1="0" x2="1" y2="0.5"><stop offset="0" stop-color="#22363d"/><stop offset="0.55" stop-color="#3f5f63"/><stop offset="1" stop-color="#7d9288"/></linearGradient>'
	+ '<linearGradient id="wool" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#16243a"/><stop offset="0.45" stop-color="#263c55"/><stop offset="0.85" stop-color="#476a86"/><stop offset="1" stop-color="#33526c"/></linearGradient></defs>');
out.push('<rect width="800" height="1000" fill="url(#room)"/>');
shape('#2c454b', 'M0 0H330L250 330L0 420Z'); shape('#1d3037', 'M0 420L250 330L210 700L0 800Z');
shape('#93a596', 'M690 0H800V520L700 480Z'); shape('#a9b39c', 'M720 0H800V230L728 210Z'); shape('#5a7a78', 'M560 0H690L700 480L640 640L600 300Z');

// Jumper, turned to the right.
shape('url(#wool)', 'M20 1000L52 870L112 790L262 706L600 706L682 772L734 870L752 1000Z');
shape('#1a2b42', 'M20 1000L52 870L112 790L200 742L236 850L206 1000Z'); shape('#2f4862', 'M112 790L262 706L330 770L236 850Z');
shape('#101c2e', 'M206 1000L236 850L262 876L244 1000Z'); shape('#567c97', 'M600 706L682 772L734 870L700 860L620 790Z');
shape('#3a5872', 'M620 790L700 860L734 870L752 1000H640Z'); shape('#1f3249', 'M610 860L640 1000H604L592 900Z');
for (let i = 0; i < 46; i++) { const x = 60 + i * 15; line(i % 2 ? '#1b2c43' : '#4a6b86', 2.4, `M${x + 16} ${930 - 55 * Math.sin(i / 46 * Math.PI)}Q${x + 4} 970 ${x} 1000`); }
// Rolled collar.
shape('#2b435c', 'M236 706L262 628L560 640L622 700L596 768L470 822L320 796Z'); shape('#1a2b41', 'M236 706L262 628L350 640L352 800L320 796Z'); shape('#5f86a1', 'M540 640L622 700L596 768L548 790Z');
for (let i = 0; i < 24; i++) { const t = i / 23, x = 262 + 340 * t; line(t > 0.6 ? '#7ba0b6' : '#3d5a75', 4, `M${x} ${652 + 18 * t}Q${x - 8} ${720} ${x + 4 - 20 * t} ${784 + 26 * Math.sin(Math.PI * t) - 22 * t}`); line('#14233a', 3, `M${x + 7} ${652 + 18 * t}Q${x - 1} ${720} ${x + 11 - 20 * t} ${784 + 26 * Math.sin(Math.PI * t) - 22 * t}`); }

// Hair at the back of the head.
shape('#76868a', 'M226 320L212 420L222 530L262 640L330 650L330 320Z');
locks([[232, 330], [200, 430], [216, 560], [262, 648]], [[312, 330], [296, 430], [290, 560], [320, 660]], 80, 11, t => mix('#56686f', '#b3b8b0', rnd() * 0.6 + t * 0.4));

// Face: the front is lit from the right, the near side lies in half shadow.
shape('#b9785a', 'M300 318L562 318L570 392L556 432L572 484L566 570L500 640L340 620L300 500Z');
shape('#7c4d44', 'M300 318H372L364 410L352 500L340 620L300 520Z');
shape('#955f4d', 'M372 318H424L392 400L372 470L392 560L352 600L352 500L364 410Z');
shape('#a96d54', 'M392 470L452 486L470 540L420 580L380 560L372 500Z');
shape('#d1906c', 'M400 476L456 482L466 520L438 548L402 532Z'); shape('#dfa27b', 'M418 482L456 484L462 508L436 520Z');
shape('#e2a57e', 'M552 446L572 484L566 560L548 556L540 480Z'); shape('#f0bd94', 'M560 462L572 484L568 520L558 510Z');
shape('#d99a74', 'M424 340H562L570 392L520 402L430 380Z');
// The cap's shadow over the forehead.
shape('#5f3b3b', 'M296 316H566L570 366L500 372L420 366L340 372L298 392Z'); shape('#7a4b43', 'M420 366L500 372L570 366L570 382L500 388L424 380Z');
// Eye sockets.
shape('#8a5546', 'M368 414L410 398L462 404L478 424L470 456L436 472L392 468L368 446Z');
shape('#a3674f', 'M504 412L540 400L562 406L556 432L560 456L536 466L508 456Z');
function eye(x, y, w, look, r) {
	const h = w * 0.36;
	shape('#d9d4c3', `M${x - w} ${y + 4}Q${x - w * 0.4} ${y - h} ${x + w * 0.3} ${y - h * 0.9}Q${x + w * 0.8} ${y - h * 0.5} ${x + w} ${y + 1}Q${x + w * 0.4} ${y + h * 0.95} ${x - w * 0.2} ${y + h * 0.9}Q${x - w * 0.7} ${y + h * 0.7} ${x - w} ${y + 4}Z`);
	shape('#a99f94', `M${x - w} ${y + 4}Q${x - w * 0.5} ${y - h} ${x - w * 0.1} ${y - h}L${x - w * 0.3} ${y + h * 0.85}Q${x - w * 0.7} ${y + h * 0.7} ${x - w} ${y + 4}Z`);
	const e = (dx, dy, rx, ry, c) => out.push(`<ellipse cx="${x + look + dx}" cy="${y + dy}" rx="${rx}" ry="${ry}" fill="${c}"/>`);
	e(0, 0, r * 0.88, r, '#1f3c44'); e(0, 0, r * 0.76, r * 0.88, '#4b7f86'); e(r * -0.15, r * 0.35, r * 0.5, r * 0.45, '#8dbdb8');
	for (let i = 0; i < 14; i++) { const a = i / 14 * 6.283; line(i % 2 ? '#79aaa9' : '#356168', 0.9, `M${x + look + Math.cos(a) * r * 0.36} ${y + Math.sin(a) * r * 0.4}L${x + look + Math.cos(a) * r * 0.7} ${y + Math.sin(a) * r * 0.8}`); }
	e(0, 0, r * 0.38, r * 0.43, '#0b1216'); e(r * 0.34, -r * 0.36, r * 0.2, r * 0.2, '#fffbea');
}
eye(420, 436, 35, 9, 14.5);
eye(531, 433, 21, 5, 13);
// Lids, lashes and bags.
shape('#2a1819', 'M382 442Q404 418 432 420Q450 423 458 437Q442 429 428 428Q404 428 382 442Z'); shape('#a86b53', 'M374 440Q388 412 426 408Q454 410 464 434Q446 419 428 419Q402 420 382 441Z'); shape('#c98863', 'M412 410Q446 408 460 428Q444 417 424 417Z');
shape('#2a1819', 'M508 437Q518 419 536 420Q549 423 554 434Q542 427 532 427Q518 428 508 437Z'); shape('#cd8d68', 'M505 434Q514 409 538 409Q553 412 557 432Q546 418 533 418Q518 419 508 436Z');
line('#6d4039', 2.4, 'M388 450Q408 459 438 452Q450 448 457 438'); line('#7d4c40', 2, 'M512 443Q526 454 550 441');
shape('#a2674f', 'M386 454Q414 466 454 450L450 470Q420 486 394 474Z'); shape('#c07f5f', 'M410 462Q434 464 452 454L448 468Q428 476 410 472Z'); shape('#6f433c', 'M394 474Q420 488 450 470Q428 494 404 486Z');
shape('#c98a66', 'M512 450Q530 460 556 446L556 464Q534 476 514 466Z'); shape('#8b5646', 'M514 466Q534 478 556 464Q538 484 518 476Z');
// Crow's feet, forehead and cheek lines.
for (const d of ['M372 440Q356 436 342 440', 'M374 448Q356 452 344 462', 'M376 456Q362 468 354 482', 'M396 498Q392 524 400 548', 'M382 494Q374 522 380 550', 'M470 398Q474 408 472 418', 'M482 394Q488 404 488 414']) { line('#5d3735', 3, d); line('#c08163', 1.6, d.replace(/(\d+) (\d+)/g, (m, a, b) => `${a} ${+b + 4}`)); }

// Nose, seen from the side.
shape('#c17a5a', 'M476 402L504 406L516 452L540 496L562 524L556 546L530 560L494 560L466 550L458 526L474 500L482 450Z');
shape('#80493f', 'M476 402L488 404L488 460L486 506L470 520L458 526L474 500L482 450Z'); shape('#9c5e4b', 'M488 440L500 470L504 520L486 536L468 528L486 506Z');
shape('#e6a67e', 'M492 406L504 406L516 452L540 496L552 512L530 514L510 480L498 440Z'); shape('#f6c79d', 'M500 424L512 452L532 488L524 492L508 462Z');
shape('#dd8f70', 'M510 500L552 512L562 524L556 546L530 552L512 534Z'); shape('#f7bfa0', 'M530 510L548 513L554 524L542 532L530 524Z');
shape('#a8644f', 'M462 524L482 516L496 532L492 552L468 550Z'); shape('#c88465', 'M468 526L482 520L490 532L478 540Z'); shape('#4a2a2b', 'M490 552L512 546L532 554L520 562L496 562Z'); line('#6a3d38', 3, 'M488 514Q500 526 496 544');

// Beard: first its mass, then the locks, darker in the depth and warm where the window lights it.
shape('#7f8d90', 'M300 440L322 470Q340 556 420 582L520 572L570 562Q604 590 606 640L610 690L592 780L560 862L536 940L486 900L420 850L350 760L304 650L286 540Z');
shape('#a9aeaa', 'M430 590L570 566Q602 590 606 640L610 690L592 780L560 862L536 940L486 900L450 760Z'); shape('#d6d1c0', 'M530 600L574 574Q604 600 608 690L590 780L556 868L536 930L520 780Z');
const beard = (t, u) => mix(mix('#5f7279', '#f3ead3', Math.min(1, Math.max(0, t * 1.05 - 0.05))), rnd() < 0.5 ? '#46585f' : '#fff8e6', rnd() * 0.34);
locks([[300, 440], [282, 580], [330, 760], [500, 912]], [[430, 590], [420, 700], [470, 820], [526, 930]], 260, 13, t => beard(t * 0.5));
locks([[420, 600], [430, 720], [480, 840], [532, 940]], [[572, 574], [632, 660], [596, 800], [542, 944]], 300, 13, t => beard(0.45 + t * 0.55));
locks([[296, 440], [276, 560], [310, 720], [470, 890]], [[572, 574], [640, 670], [604, 810], [540, 948]], 110, 5, t => beard(t + 0.12), 0.1, 1);
// Short hair where the beard begins on the cheek.
locks([[318, 462], [316, 510], [312, 570], [330, 660]], [[436, 574], [420, 620], [424, 690], [450, 760]], 130, 8, t => beard(0.2 + t * 0.4), 0, 0.75);
// Ear.
shape('#8a5548', 'M284 408L304 392L328 404L334 440L324 480L304 504L290 488Z'); shape('#a96c55', 'M288 410L304 396L322 404L314 416L300 418L296 450L290 470Z');
shape('#54343a', 'M304 424L320 420L322 446L310 466L304 450Z'); shape('#9c614e', 'M304 474L322 470L314 494L304 500Z');
// The mouth is only a shadow under the moustache.
shape('#5a4546', 'M478 612L528 600L574 610L556 621L520 626L490 621Z');
// Moustache.
shape('#aaa99f', 'M520 566L470 562L428 586L396 634L378 696L420 664L470 628L522 606Z'); shape('#e9e2ce', 'M520 566L556 560L586 584L602 626L608 676L582 644L552 616L522 606Z');
locks([[520, 564], [450, 548], [410, 610], [376, 700]], [[522, 608], [480, 622], [430, 640], [388, 698]], 120, 10, t => mix(t < 0.55 ? '#e8e1cd' : '#8d9896', rnd() < 0.5 ? '#6d7c80' : '#fffaea', rnd() * 0.42));
locks([[522, 562], [570, 548], [600, 600], [610, 684]], [[524, 608], [552, 612], [584, 634], [604, 682]], 80, 9, t => mix(t < 0.6 ? '#fbf3df' : '#b7b5a7', rnd() < 0.4 ? '#97a09c' : '#ffffff', rnd() * 0.4));
// Brows.
shape('#b4b4a9', 'M476 408L462 382L424 370L386 380L360 410L384 402L420 396L452 402Z'); shape('#ece4d0', 'M502 406L518 382L546 376L570 388L574 408L550 398L526 400Z');
locks([[478, 408], [450, 366], [400, 362], [354, 412]], [[474, 410], [446, 398], [410, 394], [366, 412]], 90, 8, t => mix(t < 0.5 ? '#ece6d4' : '#8b9492', rnd() < 0.5 ? '#6b777a' : '#fffaf0', rnd() * 0.45));
locks([[502, 408], [520, 372], [552, 370], [578, 410]], [[506, 408], [526, 396], [550, 394], [572, 408]], 50, 7, t => mix('#f4ecd8', rnd() < 0.4 ? '#9fa59f' : '#ffffff', rnd() * 0.5));

// Cap: soft crown, band and peak.
shape('#22364c', 'M214 330L182 276L190 214L258 160L390 132L520 142L604 186L622 246L586 306L400 300Z');
shape('#152439', 'M214 330L182 276L190 214L258 160L300 220L290 306Z'); shape('#2b435c', 'M258 160L390 132L440 170L400 226L300 220Z');
shape('#4c708b', 'M390 132L520 142L604 186L560 214L470 206L440 170Z'); shape('#6b91a8', 'M470 142L520 142L604 186L572 196L510 172Z'); shape('#38556f', 'M470 206L560 214L604 186L622 246L586 306L500 300Z');
shape('#1a2c42', 'M300 220L400 226L380 250L330 262L296 250ZM470 206L500 232L560 246L520 256L480 244Z'); shape('#5c819a', 'M500 232L560 222L612 230L560 246Z');
shape('#121f31', 'M210 296L300 288L420 282L520 284L588 296L584 338L500 328L400 330L300 342L222 366Z'); shape('#2a4159', 'M420 282L520 284L588 296L586 316L500 306L420 304Z');
line('#4f6d85', 2, 'M216 304Q400 280 586 302'); line('#0c1522', 2.5, 'M224 358Q400 320 584 332');
line('#c4a45f', 4.5, 'M404 326Q500 316 590 330'); line('#7f6636', 2, 'M404 330Q500 320 590 334'); out.push('<circle cx="402" cy="326" r="6.5" fill="#c9a961"/><circle cx="404" cy="324" r="2.4" fill="#fbe9b4"/>');
shape('#0c1522', 'M396 336Q500 320 588 332L650 366Q644 384 610 384Q520 358 420 366Z'); shape('#3b5871', 'M430 338Q510 324 586 334L644 364Q560 344 440 352Z'); shape('#86a9ba', 'M540 331L588 336L640 362Q600 346 548 341Z');
// Light along the edge that faces the window.
line('#ffe0b0', 3, 'M566 474Q574 488 569 512'); line('#a8c4cc', 3, 'M606 190Q624 220 620 248'); line('#8fb1c2', 3, 'M640 742Q700 790 732 868');

fs.writeFileSync(__dirname + '/../assets/portraits/old_fisherman.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="800" height="1000" viewBox="60 90 680 850">\n${out.join('\n')}\n</svg>\n`);
