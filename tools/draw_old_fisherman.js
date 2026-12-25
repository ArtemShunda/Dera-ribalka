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
// Rolled collar.
shape('#2b435c', 'M236 706L262 628L560 640L622 700L596 768L470 822L320 796Z'); shape('#1a2b41', 'M236 706L262 628L350 640L352 800L320 796Z'); shape('#5f86a1', 'M540 640L622 700L596 768L548 790Z');
for (let i = 0; i < 5; i++) { const x = 262 + i * 27; line('#3f5d78', 5, `M${x} ${640 + i * 2}L${x - 12} ${712 + i * 3}L${x + 26} ${Math.min(788, 758 + i * 6)}`); line('#14233a', 4, `M${x + 9} ${640 + i * 2}L${x - 3} ${712 + i * 3}L${x + 35} ${Math.min(790, 760 + i * 6)}`); }

// Hair at the back of the head, in folded planes like the 3D model.
shape('#8b999b', 'M226 320L210 420L222 530L262 630L340 650L340 320Z'); shape('#a5aea9', 'M268 320L262 430L276 540L306 640L340 650L340 320Z'); shape('#74858b', 'M210 420L222 530L262 630L250 520L236 410L240 330L226 320Z');

// Face: warm, with a lit front and a side in soft shadow.
shape('#cc8c68', 'M296 318L564 318L573 396L572 438Q586 466 582 520L570 590L500 640L340 620L296 500Z');
shape('#a5674f', 'M296 318H384L376 420L352 500L350 620L296 520Z');
shape('#b97857', 'M384 318H430L398 400L372 470L386 570L350 600L352 500L376 420Z');
shape('#e0a07a', 'M560 404L573 396L572 438Q586 466 582 520L574 570L548 556Z');
shape('#8a5344', 'M296 316H566L570 366Q430 356 298 388Z');
// Cheekbones, a little red from the wind.
shape('#dc9a74', 'M388 486L432 470L468 484L474 530L440 578L396 556Z'); shape('#d28a69', 'M396 556L402 516L452 512L474 530L440 578Z'); shape('#e6ac86', 'M402 490L432 476L460 488L448 502L410 506Z');

// The far eye is narrower, and stays inside the edge of the face.
const FAR = 'transform="translate(508 0) scale(0.86 1) translate(-508 0)"';
// Eyes that look at whoever he talks to, half closed by a smile.
function eye(x, y, r) {
	out.push(`<circle cx="${x}" cy="${y}" r="${r}" fill="#35565f"/><circle cx="${x}" cy="${y + 2}" r="${r * 0.74}" fill="#5b8790"/><circle cx="${x}" cy="${y}" r="${r * 0.48}" fill="#172126"/><circle cx="${x + r * 0.36}" cy="${y - r * 0.3}" r="${r * 0.22}" fill="#fff8e4"/>`);
}
shape('#e4dac5', 'M382 450L404 430L446 430L464 446L440 459L404 460Z'); eye(421, 442, 16.5);
shape('#e4dac5', 'M511 447L524 430L550 430L562 442L546 457L524 458Z', FAR); out.push(`<g ${FAR}>`); eye(533, 441, 14.5); out.push('</g>');
// Heavy, folded lids, that hang at the outer corner.
shape('#b97857', 'M366 456L374 420L410 404L456 406L478 428L474 448L446 435L406 435L382 452Z'); shape('#cb8a67', 'M374 420L410 404L456 406L478 428L448 424L408 424Z');
shape('#cf8f6b', 'M504 446L508 420L530 406L558 410L571 434L566 446L550 434L525 434L511 448Z', FAR); shape('#e0a27c', 'M508 420L530 406L558 410L571 434L552 424L526 424Z', FAR);
shape('#4a2f2d', 'M374 460L382 449L406 432L446 432L471 449L445 438L407 438Z'); shape('#4a2f2d', 'M506 451L525 431L550 431L568 449L549 437L526 437Z', FAR);
// The cheeks push up the lower lids: he is smiling.
shape('#d08e6a', 'M380 452L404 459L440 458L466 447L468 460L438 474L400 474Z'); shape('#a9694f', 'M392 470L402 474L438 474L462 464L438 482L404 482Z');
shape('#dd9f79', 'M510 449L524 457L546 456L565 444L568 456L548 470L522 470Z', FAR); shape('#b97857', 'M518 467L548 470L562 460L548 477L524 477Z', FAR);
shape('#8d5445', 'M370 446L340 436L352 446ZM368 458L338 462L354 466ZM374 470L350 488L368 482Z');

// A big, bony nose.
shape('#cc8764', 'M480 416L508 416L518 456L556 492L580 516L574 548L540 566L494 564L468 550L462 522L478 488Z');
shape('#a0604c', 'M480 416L492 416L496 470L486 508L492 564L468 550L462 522L478 488Z'); shape('#edb68f', 'M496 420L508 416L518 456L552 488L534 498L508 466Z');
shape('#de9777', 'M534 498L552 488L580 516L562 526L540 520Z'); shape('#d08063', 'M508 466L534 498L540 520L520 548L494 540L488 506Z'); shape('#c37458', 'M540 520L562 526L580 516L574 548L540 566L520 548Z'); shape('#f3c3a0', 'M538 500L552 494L566 510L550 514Z');
shape('#834b42', 'M494 564L520 550L540 566L574 548L562 566L530 574Z'); shape('#8a5145', 'M468 550L472 524L486 516L480 540L488 560Z');

// Beard: large folded planes, lighter where the window reaches them.
for (const [color, d] of [
	['#84949a', 'M302 440L322 476L352 556L330 642L300 640L286 540Z'], ['#98a4a4', 'M352 556L430 594L390 664L344 732L300 640L330 642Z'],
	['#8a989b', 'M344 732L390 664L470 704L440 802L410 800Z'], ['#bcbfb4', 'M430 594L526 600L540 704L470 704L390 664Z'],
	['#aeb4ac', 'M470 704L540 704L520 812L490 880L410 800L440 802Z'], ['#dad4c2', 'M526 600L592 592L618 650L540 704Z'],
	['#ebe3d0', 'M540 704L618 650L614 732L586 822L520 812Z'], ['#cfcab9', 'M520 812L586 822L540 900L490 880Z'],
	['#74858b', 'M400 690L428 770L446 822L418 776ZM322 560L324 640L344 712L314 640Z'], ['#94a0a0', 'M486 716L496 790L494 850L480 780Z'], ['#c9c4b3', 'M572 700L574 760L554 824L560 760Z'],
	['#a9b0a9', 'M452 640L460 690L450 700L440 650Z'], ['#fbf4e2', 'M606 664L614 732L596 790L598 720Z'],
]) shape(color, d);
// Ear.
shape('#a5674f', 'M284 408L304 390L330 402L336 440L326 478L304 500L290 484Z'); shape('#c4825f', 'M290 412L306 398L324 406L316 420L302 424L298 456L292 472Z'); shape('#7a4640', 'M306 430L322 424L322 448L310 464Z');

// The moustache hides the mouth.
shape('#75868b', 'M440 672L478 640L528 618L566 636L584 654L528 646Z');
shape('#aab0a8', 'M368 676L420 636L470 610L528 594L528 626L478 650L424 674Z'); shape('#c9c4b4', 'M620 660L588 628L556 604L528 594L528 626L566 644Z');
shape('#e6decb', 'M528 564L470 556L424 584L386 630L368 676L420 636L470 610L528 594Z'); shape('#f8f0dd', 'M528 564L566 560L598 586L616 628L620 660L588 628L556 604L528 594Z');
shape('#cdc8b8', 'M424 584L386 630L368 676L396 640L436 600Z'); shape('#a3aaa4', 'M528 564L522 582L528 600L534 582Z');
// Bushy brows, higher in the middle: kind, not stern.
shape('#aab0a7', 'M356 424L378 392L420 372L464 370L482 388L474 402L440 394L404 398L378 410Z'); shape('#ebe3d0', 'M356 424L372 388L416 366L462 364L482 388L456 382L416 384L382 400Z');
shape('#d5cfbd', 'M502 388L516 372L550 368L574 388L580 416L558 396L530 394L508 402Z', FAR); shape('#f8f0dd', 'M502 388L516 372L550 368L574 388L580 416L562 388L536 382Z', FAR);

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


fs.writeFileSync(__dirname + '/../assets/portraits/old_fisherman.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="800" height="1000" viewBox="60 90 680 850">\n${out.join('\n')}\n</svg>\n`);
