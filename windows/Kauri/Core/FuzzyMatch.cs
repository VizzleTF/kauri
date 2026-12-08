namespace Kauri.Core;

/// <summary>
/// Fuzzy matching for the menu search. Every word of the query must occur in the text, either as
/// a substring or as a subsequence with small gaps ("dkcmp" finds "docker compose"); a higher
/// score means a closer match.
/// </summary>
public static class FuzzyMatch
{
    const int MaxTextLength = 10_000;

    /// <summary>Null when the text does not match.</summary>
    public static int? Score(string query, string text)
    {
        var words = query.ToLowerInvariant().Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries);
        if (words.Length == 0) return null;
        var hay = (text.Length > MaxTextLength ? text[..MaxTextLength] : text).ToLowerInvariant();
        int total = 0;
        foreach (var w in words)
        {
            var s = WordScore(w, hay);
            if (s == null) return null;
            total += s.Value;
        }
        return total;
    }

    static bool IsBoundary(string hay, int i) => i == 0 || !char.IsLetterOrDigit(hay[i - 1]);

    static int? WordScore(string word, string hay)
    {
        int at = hay.IndexOf(word, StringComparison.Ordinal);
        if (at >= 0)
            return 1000 + word.Length * 10 + (IsBoundary(hay, at) ? 200 : 0) - Math.Min(at, 500) / 5;

        // tightest window that holds the word as a subsequence: scan forward to complete a
        // match, then back from its end to its latest possible start
        int m = word.Length, bestSpan = int.MaxValue, bestStart = 0, from = 0;
        while (from < hay.Length)
        {
            int j = 0, k = from;
            for (; k < hay.Length && j < m; k++)
                if (hay[k] == word[j]) j++;
            if (j < m) break;
            int end = k - 1, s = end;
            j = m - 1;
            for (; ; s--)
                if (hay[s] == word[j] && --j < 0) break;
            if (end - s + 1 < bestSpan) { bestSpan = end - s + 1; bestStart = s; }
            from = s + 1;
        }
        if (bestSpan == int.MaxValue || bestSpan > m * 4 + 8) return null;
        return 500 + m * 10 - (bestSpan - m) * 5 + (IsBoundary(hay, bestStart) ? 50 : 0) - Math.Min(bestStart, 500) / 5;
    }
}
