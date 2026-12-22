import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';


test('ReactとASP.NET Coreを通常選択すると、フロントと対応APIのGETが応答待ちのまま両方開始される', async () => {
    /** ページのクリック操作と、その操作が開始したHTTP要求。 */
    const { click, requests } = arrangeForKizamuSelection();

    click();
    await new Promise(setImmediate);

    assert.deepEqual(requests.sort((left, right) => left.url.localeCompare(right.url)), [
        { url: 'https://kizamu-aspnet-health.jollybush-ccde0076.japaneast.azurecontainerapps.io/api/health', method: 'GET' },
        { url: 'https://kizamu-react-aspnet.jollybush-ccde0076.japaneast.azurecontainerapps.io/', method: 'GET' }
    ]);
});

/**
 * 実際のポータルのリンクと読み込まれるスクリプトを使い、クリックによって発生するHTTP要求を観測できるようにする。
 * 要求はどちらも完了させないため、直列で要求する実装は2件の期待を満たせない。
 */
function arrangeForKizamuSelection() {
    /** ポータルのHTMLを基準とした相対リソースの参照先。 */
    const page = new URL('../../site/index.html', import.meta.url);
    /** 公開ページと同じリンクとスクリプト参照を含むHTML。 */
    const html = readFileSync(page, 'utf8');
    /** 利用者が構成を選ぶ、実HTML上のKizamuセクション。 */
    const kizamuSection = html.match(/<section\b[^>]*\bid="kizamu"[^>]*>[\s\S]*?<\/section>/u)?.[0];
    assert.ok(kizamuSection);
    /** 利用者が選択する、Kizamuセクション内のReact + ASP.NET Coreのリンク。 */
    const selectedTag = kizamuSection.match(/<a\b[^>]*aria-label="ReactとASP\.NET CoreのKizamuを開く"[^>]*>/u)?.[0];
    assert.ok(selectedTag);
    /** 実HTMLで宣言されたリンク属性。 */
    const attributes = Object.fromEntries(Array.from(selectedTag.matchAll(/([\w-]+)="([^"]*)"/gu), ([, name, value]) => [name, value]));
    /** クリック操作を受けるリンク。 */
    const link = new EventTarget();
    Object.assign(link, {
        href: attributes.href,
        target: attributes.target ?? '',
        dataset: Object.fromEntries(Object.entries(attributes).filter(([name]) => name.startsWith('data-')).map(([name, value]) => [name.slice(5).replace(/-([a-z])/gu, (_, character) => character.toUpperCase()), value])),
        getAttribute: name => attributes[name] ?? null,
        hasAttribute: name => Object.hasOwn(attributes, name),
        matches: selector => matchesAnchor(selector, attributes),
        closest: selector => matchesAnchor(selector, attributes) ? link : null
    });
    /** 実HTMLの選択対象リンクを含み、直接登録したイベントと委譲イベントを受ける文書。 */
    const document = new EventTarget();
    Object.assign(document, {
        readyState: 'complete',
        querySelectorAll: selector => matchesAnchor(selector, attributes) ? [link] : [],
        querySelector: selector => matchesAnchor(selector, attributes) ? link : null
    });
    /** 応答待ちを解消せずに記録するHTTP要求。 */
    const requests = [];
    /** ページのスクリプトに渡すブラウザーの操作とテスト用の通信口。 */
    const browser = {
        document,
        HTMLAnchorElement: EventTarget,
        fetch: (input, options) => {
            requests.push({ url: String(input), method: options?.method ?? 'GET' });
            return new Promise(() => {});
        },
        URL,
        AbortController,
        AbortSignal,
        setTimeout: () => 0,
        clearTimeout: () => {}
    };
    browser.window = browser;
    /** 実HTMLの外部スクリプト参照を読み込む。 */
    for (const [, source] of html.matchAll(/<script\b[^>]*\bsrc="([^"]+)"[^>]*>/gu)) {
        runInNewContext(readFileSync(new URL(source, page), 'utf8'), browser);
    }
    document.dispatchEvent(new Event('DOMContentLoaded'));
    return {
        requests,
        click: () => {
            /** 修飾キーを使用しない左クリック。リンク、文書の順にイベントを配信する。 */
            const event = new Event('click', { bubbles: true, cancelable: true });
            Object.defineProperties(event, {
                target: { value: link },
                button: { value: 0 },
                ctrlKey: { value: false },
                metaKey: { value: false },
                altKey: { value: false },
                shiftKey: { value: false }
            });
            link.dispatchEvent(event);
            if (!event.cancelBubble) document.dispatchEvent(event);
        }
    };
}

/**
 * 実HTMLで確認したKizamuセクション内のリンクに対して、要素名・属性の条件による選択を再現する。
 * 対応する祖先指定は #kizamu のみで、対応外のセレクターは一致しない。
 * @param {string} selector アンカーに適用するCSSセレクター。
 * @param {Record<string, string>} attributes リンクの実HTMLから得た属性。
 * @returns {boolean} リンクがセレクターの要素と属性の条件を満たすか。
 */
function matchesAnchor(selector, attributes) {
    /** 子孫セレクターのうち、実際にリンクを選択する部分。 */
    const selectorForLink = selector.trim().match(/^(?:#kizamu\s+)?(a?(?:\[[\w-]+(?:="[^"]*")?\])+|a)$/u)?.[1];
    if (!selectorForLink) return false;

    return Array.from(selectorForLink.matchAll(/\[([\w-]+)(?:="([^"]*)")?\]/gu)).every(([, name, value]) =>
        Object.hasOwn(attributes, name) && (value === undefined || attributes[name] === value));
}
