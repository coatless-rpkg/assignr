// The diagrams and the logo have a light and a dark file. Pages name the light
// one, and this swaps it when a reader uses the light switch.
(function () {
  const root = document.documentElement;

  function fitTheme() {
    const dark = root.getAttribute("data-bs-theme") === "dark";

    // A <source> follows the system and not the light switch
    document.querySelectorAll("main picture source").forEach((x) => x.remove());

    document.querySelectorAll("main img.diagram").forEach((image) => {
      swap(image, image.src.replace(/-(light|dark)\.svg$/, dark ? "-dark.svg" : "-light.svg"));
    });

    // The home page shows the animated logo
    document.querySelectorAll("img.logo").forEach((image) => {
      image.dataset.logo = image.dataset.logo || image.src;
      const site = image.dataset.logo.replace(/logo\.svg$/, "");
      const name = "logo" + (isHome(site) ? "-animated" : "") + (dark ? "-dark" : "");
      swap(image, name === "logo" ? image.dataset.logo : site + "reference/figures/" + name + ".svg");
    });
  }

  function isHome(site) {
    return location.href.replace(/(index\.html)?([?#].*)?$/, "") === site;
  }

  function swap(image, src) {
    if (image.src !== src) image.src = src;
  }

  // Images are swapped while the page loads, so that the wrong one never shows
  new MutationObserver(fitTheme).observe(root, {
    attributes: true,
    attributeFilter: ["data-bs-theme"],
    childList: true,
    subtree: true
  });
})();
