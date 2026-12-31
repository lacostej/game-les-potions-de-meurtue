// Écran de chargement (choix d'Elena) : Meurtue marche au-dessus de la barre verte.
// Ses dessins debout.png et court.png sont copiés à côté de index.html par web.yml.
(function () {
  function demarrer() {
    var barre = document.getElementById('status-progress');
    if (!barre) return;
    var meurtue = document.createElement('img');
    meurtue.id = 'meurtue-qui-marche';
    meurtue.alt = '';
    meurtue.style.cssText = 'position:fixed;height:90px;z-index:10;pointer-events:none;' +
      'transform-origin:50% 100%;';
    document.body.appendChild(meurtue);
    var dessins = ['meurtue_debout.png', 'meurtue_court.png'];
    var pas = 0;
    var x = 0;   // où il en est (0 à 1), pour qu'il marche doucement
    var minuterie = setInterval(function () {
      // La barre disparaît quand le jeu commence : Meurtue part aussi.
      if (!document.body.contains(barre) || barre.offsetParent === null) {
        meurtue.remove();
        clearInterval(minuterie);
        return;
      }
      var r = barre.getBoundingClientRect();
      var but = barre.max > 0 && barre.value > 0 ? barre.value / barre.max : 0;
      x += Math.max(0.004, (but - x) * 0.2);   // il marche toujours un peu, même sans nouvelles
      if (x > 1) x = but < 1 ? 0 : 1;           // arrivé au bout trop tôt : il recommence
      pas += 1;
      meurtue.src = dessins[pas % 2];
      var saut = (pas % 2) ? -8 : 0;           // petit sautillement, comme dans le jeu
      meurtue.style.left = (r.left + x * r.width - 45) + 'px';
      meurtue.style.top = (r.top - 95 + saut) + 'px';
    }, 180);
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', demarrer);
  } else {
    demarrer();
  }
})();
