/** Kizamu のリンク選択時に対応するフロントと API の起動要求を開始する。 */
for (const link of document.querySelectorAll('[data-kizamu-api]')) {
    link.addEventListener('click', () => {
        fetch(link.href);
        fetch(link.dataset.kizamuApi);
    });
}
