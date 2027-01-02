.pragma library

var _dpPrev2 = new Int32Array(64);
var _dpPrev = new Int32Array(64);
var _dpCurr = new Int32Array(64);

function _ensureDp(n) {
    if (_dpPrev.length < n) {
        let size = Math.max(n, _dpPrev.length * 2);
        _dpPrev2 = new Int32Array(size);
        _dpPrev = new Int32Array(size);
        _dpCurr = new Int32Array(size);
    }
}

function normalize(text) {
    if (!text) return "";
    let str = String(text);
    str = str.replace(/([a-z0-9])([A-Z])/g, "$1 $2");
    if (typeof str.normalize === "function") {
        str = str.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    }
    str = str.toLowerCase();
    str = str.replace(/[-_/.:›()[\],;+|\\]+/g, " ");
    return str.replace(/\s+/g, " ").trim();
}

function compact(normText) {
    return normText ? normText.replace(/\s+/g, "") : "";
}

function splitWords(normText) {
    return normText ? normText.split(" ").filter(w => w.length > 0) : [];
}

function tokenize(query) {
    let norm = normalize(query);
    if (!norm) return [];
    let raw = norm.split(" ");
    let out = [];
    for (let i = 0; i < raw.length; i++) {
        if (raw[i] && out.indexOf(raw[i]) === -1) out.push(raw[i]);
    }
    return out;
}

function prepareQuery(query) {
    let norm = normalize(query);
    if (!norm) return { norm: "", compact: "", tokens: [], highlightTokens: [] };
    let raw = norm.split(" ");
    let tokens = [];
    let highlightTokens = [];
    for (let i = 0; i < raw.length; i++) {
        let w = raw[i];
        if (w && tokens.indexOf(w) === -1) {
            tokens.push(w);
            if (w.length >= 2) highlightTokens.push(w);
        }
    }
    return {
        norm: norm,
        compact: compact(norm),
        tokens: tokens,
        highlightTokens: highlightTokens
    };
}

function acronym(words) {
    if (!words || words.length < 2) return "";
    let out = "";
    for (let i = 0; i < words.length; i++) {
        if (words[i].length > 0) out += words[i][0];
    }
    return out;
}

function prepareEntry(title, desc, section, tabTitle, subtabTitle, keywords, tabKey, subtabKey, id) {
    let titleNorm = normalize(title);
    let sectionNorm = normalize(section);
    let keywordsNorm = normalize([keywords, id].join(" "));
    let descNorm = normalize(desc);

    let titleWords = splitWords(titleNorm);
    let sectionWords = splitWords(sectionNorm);
    let keywordWords = splitWords(keywordsNorm);
    let descWords = splitWords(descNorm);

    return {
        title: titleNorm,
        titleWords: titleWords,
        titleAcronym: acronym(titleWords),
        section: sectionNorm,
        sectionWords: sectionWords,
        keywords: keywordsNorm,
        keywordWords: keywordWords,
        desc: descNorm,
        descWords: descWords,
        placeWords: splitWords(normalize([tabTitle, subtabTitle, tabKey, subtabKey].join(" ")))
    };
}

function damerauDistance(a, b, maxDist) {
    let la = a.length;
    let lb = b.length;
    if (Math.abs(la - lb) > maxDist) return maxDist + 1;
    if (la === 0) return lb;
    if (lb === 0) return la;

    _ensureDp(lb + 1);
    let prev2 = _dpPrev2;
    let prev = _dpPrev;
    let curr = _dpCurr;
    let hasPrev2 = false;

    for (let j = 0; j <= lb; j++) prev[j] = j;

    for (let i = 1; i <= la; i++) {
        curr[0] = i;
        let rowMin = i;
        let ca = a.charCodeAt(i - 1);
        let caPrev = i > 1 ? a.charCodeAt(i - 2) : -1;

        for (let j = 1; j <= lb; j++) {
            let cb = b.charCodeAt(j - 1);
            let cost = ca === cb ? 0 : 1;
            let del = prev[j] + 1;
            let ins = curr[j - 1] + 1;
            let sub = prev[j - 1] + cost;
            let val = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
            if (hasPrev2 && j > 1 && ca === b.charCodeAt(j - 2) && caPrev === cb) {
                let trans = prev2[j - 2] + 1;
                if (trans < val) val = trans;
            }
            curr[j] = val;
            if (val < rowMin) rowMin = val;
        }
        if (rowMin > maxDist) return maxDist + 1;
        let tmp = prev2;
        prev2 = prev;
        prev = curr;
        curr = tmp;
        hasPrev2 = true;
    }
    return prev[lb];
}

function isAdjacentTransposition(a, b) {
    if (a.length !== b.length || a.length < 3) return false;
    let diff = -1;
    for (let i = 0; i < a.length; i++) {
        if (a.charCodeAt(i) !== b.charCodeAt(i)) {
            if (diff !== -1) return false;
            if (i + 1 >= a.length) return false;
            if (a.charCodeAt(i) !== b.charCodeAt(i + 1) || a.charCodeAt(i + 1) !== b.charCodeAt(i)) return false;
            diff = i;
            i++;
        }
    }
    return diff !== -1;
}

function fuzzyWordScore(token, words, baseScore, stepPenalty) {
    let len = token.length;
    if (len < 4 || !words || words.length === 0) return -1;

    if (len === 4) {
        for (let i = 0; i < words.length; i++) {
            if (isAdjacentTransposition(token, words[i])) return baseScore;
        }
        return -1;
    }

    let maxDist = len >= 7 ? 2 : 1;
    let bestDist = maxDist + 1;

    for (let i = 0; i < words.length; i++) {
        let w = words[i];
        if (w.length < 4) continue;
        let d = damerauDistance(token, w, Math.min(maxDist, bestDist - 1));
        if (d < bestDist) {
            bestDist = d;
            if (bestDist === 1) break;
        }
        if (w.length > len + 1) {
            let pref = w.slice(0, len);
            if (damerauDistance(token, pref, 1) <= 1) {
                bestDist = 1;
                break;
            }
        }
    }

    if (bestDist <= maxDist) return Math.max(4, baseScore - (bestDist - 1) * stepPenalty);
    return -1;
}

function matchWords(token, words, exactScore, prefixScore) {
    let best = -1;
    for (let i = 0; i < words.length; i++) {
        let w = words[i];
        if (w === token) return exactScore;
        if (w.indexOf(token) === 0 && prefixScore > best) best = prefixScore;
    }
    return best;
}

function joinedMatch(token, words) {
    for (let i = 0; i < words.length; i++) {
        let joined = words[i];
        for (let j = i + 1; j < words.length && token.indexOf(joined) === 0; j++) {
            joined += words[j];
            if (joined.indexOf(token) === 0) return true;
        }
    }
    return false;
}

function scoreToken(token, entry, fuzzy) {
    let best = -1;

    let tw = matchWords(token, entry.titleWords, 120, 96);
    if (tw > best) best = tw;
    if (best < 100 && entry.titleAcronym && entry.titleAcronym === token && token.length >= 2) best = 100;
    if (best < 76 && token.length >= 4 && joinedMatch(token, entry.titleWords)) best = 76;
    if (best < 58 && entry.title.indexOf(token) !== -1) best = 58;

    let kw = matchWords(token, entry.keywordWords, 84, 68);
    if (kw > best) best = kw;
    let sw = matchWords(token, entry.sectionWords, 80, 66);
    if (sw > best) best = sw;

    if (best < 54 && token.length >= 4 && (joinedMatch(token, entry.keywordWords) || joinedMatch(token, entry.sectionWords))) best = 54;
    if (best < 40 && (entry.keywords.indexOf(token) !== -1 || entry.section.indexOf(token) !== -1)) best = 40;

    let dw = matchWords(token, entry.descWords, 56, 44);
    if (dw > best) best = dw;
    if (best < 32 && entry.desc.indexOf(token) !== -1) best = 32;

    if (best >= 0 || !fuzzy) return best;

    let ft = fuzzyWordScore(token, entry.titleWords, 46, 16);
    if (ft > best) best = ft;
    let fk = fuzzyWordScore(token, entry.keywordWords, 34, 12);
    if (fk > best) best = fk;
    let fs = fuzzyWordScore(token, entry.sectionWords, 32, 12);
    if (fs > best) best = fs;
    let fd = fuzzyWordScore(token, entry.descWords, 22, 8);
    if (fd > best) best = fd;

    return best;
}

function placeScore(token, words) {
    let score = matchWords(token, words, 80, 66);
    return score < 0 && token.length >= 4 && joinedMatch(token, words) ? 54 : score;
}

function scoreEntry(entry, query, fuzzy, required) {
    let tokens = query.tokens;
    let total = 0;
    let found = 0;
    let titleHits = 0;
    let own = false;

    for (let i = 0; i < tokens.length; i++) {
        let ownScore = scoreToken(tokens[i], entry, fuzzy);
        let s = Math.max(ownScore, placeScore(tokens[i], entry.placeWords));
        if (s < 0 || (required < tokens.length && (s < 66 || tokens[i].length < 3))) continue;
        found++;
        if (ownScore >= 0) own = true;
        total += s;
        if (s >= 76) titleHits++;
    }
    if (found < required || !own) return -1;

    let avg = total / tokens.length;
    if (entry.title === query.norm) avg += 220;
    else if (entry.title.indexOf(query.norm) === 0) avg += 120;
    else if (entry.title.indexOf(query.norm) !== -1) avg += 65;
    else if (query.compact.length >= 4 && joinedMatch(query.compact, entry.titleWords)) avg += 50;
    else if (entry.keywords.indexOf(query.norm) !== -1 || entry.section.indexOf(query.norm) !== -1) avg += 30;
    else if (entry.desc.indexOf(query.norm) !== -1) avg += 18;

    if (tokens.length > 1 && titleHits === tokens.length) avg += 40;
    if (tokens.length > 1 && (entry.titleWords.indexOf(query.compact) !== -1 || entry.keywordWords.indexOf(query.compact) !== -1)) avg += 120;
    avg -= Math.min(8, entry.title.length * 0.08);
    return avg;
}

function search(items, query, prepare) {
    let count = query.tokens.length;
    if (count === 0) return [];
    let passes = [[false, count], [true, count]];
    for (let required = count - 1; required > 0; required--) passes.push([false, required]);

    for (let [fuzzy, required] of passes) {
        let hits = [];
        for (let i = 0; i < items.length; i++) {
            let score = scoreEntry(prepare(items[i]), query, fuzzy, required);
            if (score >= 0) hits.push({ item: items[i], score: score, order: i });
        }
        if (hits.length > 0) {
            let best = Math.max(0, ...hits.filter(hit => !hit.item.isPage).map(hit => hit.score));
            return hits.filter(hit => hit.score >= best * 0.4).sort((a, b) => b.score - a.score || a.order - b.order);
        }
    }
    return [];
}

function escapeHtml(text) {
    return String(text || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;");
}

function highlightMatch(text, queryOrTokens, color) {
    let raw = String(text || "");
    if (!raw) return "";
    let tokens = Array.isArray(queryOrTokens) ? queryOrTokens : tokenize(queryOrTokens).filter(t => t.length >= 2);
    if (tokens.length === 0) return escapeHtml(raw);

    let lower = raw.toLowerCase();
    let ranges = [];
    for (let i = 0; i < tokens.length; i++) {
        let tok = tokens[i];
        let idx = lower.indexOf(tok);
        while (idx !== -1) {
            ranges.push([idx, idx + tok.length]);
            idx = lower.indexOf(tok, idx + tok.length);
        }
    }
    if (ranges.length === 0) return escapeHtml(raw);

    ranges.sort((a, b) => a[0] - b[0] || b[1] - a[1]);
    let merged = [ranges[0]];
    for (let i = 1; i < ranges.length; i++) {
        let last = merged[merged.length - 1];
        if (ranges[i][0] <= last[1]) {
            if (ranges[i][1] > last[1]) last[1] = ranges[i][1];
        } else {
            merged.push(ranges[i]);
        }
    }

    let out = "";
    let pos = 0;
    let col = String(color || "#cba6f7");
    for (let i = 0; i < merged.length; i++) {
        let r = merged[i];
        if (r[0] > pos) out += escapeHtml(raw.slice(pos, r[0]));
        out += "<font color=\"" + col + "\">" + escapeHtml(raw.slice(r[0], r[1])) + "</font>";
        pos = r[1];
    }
    if (pos < raw.length) out += escapeHtml(raw.slice(pos));
    return out;
}
