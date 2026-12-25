const comma = n => String(n).replace(".", ",");
const plural = (n, word) => `${n} ${word}${n > 1 ? "s" : ""}`;
const pointsFr = n => `${comma(n)} point${n >= 2 ? "s" : ""}`;
const pointsEn = n => `${n} point${n === 1 ? "" : "s"}`;
const percent = chance => Math.round(chance * 100);
const list = parts => `${parts.filter(Boolean).join(", ")}.`;
const PAIRS = {
  options: ["Options", "Options"],
  score: ["Score", "Score"],
  deadStones: ["Pierres mortes", "Dead stones"],
  computer: ["Ordinateur", "Computer"],
  forceNote: ["Un changement en cours de partie vaut pour la partie suivante.", "A change mid-game applies to the next game."],
  language: ["Langue", "Language"],
  close: ["Fermer", "Close"],
  pass: ["Passer", "Pass"],
  undo: ["Annuler", "Undo"],
  resign: ["Abandon", "Resign"],
  hint: ["Conseil", "Hint"],
  next: ["Partie suivante", "Next game"],
  black: ["Noir", "Black"],
  white: ["Blanc", "White"],
  territory: ["Territoire", "Territory"],
  prisoners: ["Prisonniers", "Prisoners"],
  komi: ["Komi", "Komi"],
  total: ["Total", "Total"],
  accept: ["Accepter", "Accept"],
  dispute: ["Contester, continuer", "Dispute, continue"],
  board: ["Goban 9×9. Flèches pour déplacer le curseur, Entrée pour jouer.", "9×9 Go board. Arrow keys move the cursor, Enter plays."],
  forces: [["Facile", "Moyen", "Fort"], ["Easy", "Medium", "Strong"]],
  yourTurn: ["À vous de jouer.", "Your turn."],
  thinking: ["L'ordinateur réfléchit…", "Computer is thinking…"],
  computerPasses: ["L'ordinateur passe.", "Computer passes."],
  twoPasses: ["Deux passes…", "Two passes…"],
  searching: ["Recherche d'un coup…", "Searching for a move…"],
  ko: ["Coup interdit : ko.", "Illegal move: ko."],
  illegal: ["Coup interdit.", "Illegal move."],
  continues: ["La partie continue. Jouez pour régler les groupes contestés, puis passez.", "Game continues. Play to settle the contested groups, then pass."],
  over: ["Partie terminée.", "Game over."],
  error: ["Erreur inattendue. Annulez le dernier coup ou rechargez la page.", "Unexpected error. Undo the last move or reload the page."],
  tie: ["Égalité.", "Draw."],
  won: ["Gagné", "Won"],
  lost: ["Perdu", "Lost"],
  completed: ["Félicitations, vous avez terminé le parcours !", "Congratulations, you've completed the path!"],
  noGames: ["Aucune partie jouée.", "No games played."],
  scorePending: ["Score…", "Score…"],
  number: [comma, String],
  wins: [(color, n) => `${color} gagne de ${pointsFr(n)}.`, (color, n) => `${color} wins by ${pointsEn(n)}.`],
  scored: [result => `Deux passes. ${result}`, result => `Two passes. ${result}`],
  byResign: [verdict => `${verdict} par abandon.`, verdict => `${verdict} by resignation.`],
  byPoints: [(verdict, n) => `${verdict} de ${pointsFr(n)}.`, (verdict, n) => `${verdict} by ${pointsEn(n)}.`],
  scoreLine: [(black, white) => `Score : Noir ${comma(black)}, Blanc ${comma(white)}.`, (black, white) => `Score: Black ${black}, White ${white}.`],
  played: [n => `${plural(n, "partie")} jouée${n > 1 ? "s" : ""}`, n => `${plural(n, "game")} played`],
  victories: [n => plural(n, "victoire"), n => plural(n, "win")],
  ties: [n => plural(n, "égalité"), n => plural(n, "draw")],
  youPlay: [(kyu, color) => `${kyu} kyu · vous jouez ${color}`, (kyu, color) => `${kyu} kyu · you play ${color}`],
  handicap: [n => `${plural(n, "pierre")} de handicap`, n => plural(n, "handicap stone")],
  marked: ["le coup marqué", "the marked move"],
  passAdvice: ["passer, plus aucun coup ne rapporte", "pass, no move gains anything"],
  advise: [why => `Conseil : ${why}.`, why => `Hint: ${why}.`],
  chances: [chance => ` Vos chances : ${percent(chance)} %.`, chance => ` Your chances: ${percent(chance)}%.`],
  capture: ["capturer", "capture"],
  ladder: ["prendre en échelle", "ladder capture"],
  save: ["sauver la chaîne menacée", "save the threatened chain"],
  connect: ["relier vos groupes", "connect your groups"],
  cut: ["couper les groupes adverses", "cut the opponent's groups"],
  eye: ["faire un œil", "make an eye"],
  kill: ["détruire l'œil adverse", "destroy the opponent's eye"],
  run: ["renforcer le groupe faible", "strengthen the weak group"],
  center: ["prendre le centre", "take the center"],
  approach: ["s'installer près du centre", "approach the center"]
};
const textsOf = index => {
  const t = Object.fromEntries(Object.entries(PAIRS).map(([key, pair]) => [key, pair[index]]));
  const color = black => black ? t.black : t.white;
  const verdict = won => won ? t.won : t.lost;
  return {
    ...t,
    wins: (black, n) => t.wins(color(black), n),
    outcome: (won, n) => n === null ? t.byResign(verdict(won)) : t.byPoints(verdict(won), n),
    games: (count, wins, ties) => list([t.played(count), t.victories(wins), ties && t.ties(ties)]),
    level: ({ kyu, human, stones }) => [t.youPlay(kyu, color(human === 1)), stones && t.handicap(stones)].filter(Boolean).join(" · "),
    hintLine: (move, reason, chance) => {
      const why = move ? t[reason] || t.marked : t.passAdvice;
      return t.advise(why) + (chance ? t.chances(chance) : "");
    }
  };
};
export const TEXTS = { fr: textsOf(0), en: textsOf(1) };
export const pickLanguage = (saved, preferred) => {
  if (TEXTS[saved]) return saved;
  return /^fr/i.test(preferred || "") ? "fr" : "en";
};
