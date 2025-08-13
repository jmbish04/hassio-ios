// A simple fixed-window rate limiter using Cloudflare KV.

interface RateLimitData {
    count: number;
    expiry: number;
}

/**
 * Creates a Hono middleware for rate limiting.
 * @param limit The maximum number of requests allowed within the window.
 * @param windowSeconds The duration of the time window in seconds.
 * @returns Hono middleware function.
 */
export const rateLimit = (
    { limit, windowSeconds }: { limit: number, windowSeconds: number }
) => {
    return async (c: any, next: any) => {
        // Use a stable identifier for the client, IP is a reasonable choice.
        const ip = c.req.header('CF-Connecting-IP') || 'unknown';
        if (ip === 'unknown') {
            // Don't rate limit requests where we can't identify the client IP.
            // Or, you could apply a stricter global limit.
            await next();
            return;
        }
        const key = `rl:${ip}`;

        const now = Date.now();
        let data: RateLimitData | null = await c.env.KV.get(key, 'json');

        if (!data || data.expiry < now) {
            // If no record, or the record is expired, start a new window.
            data = { count: 1, expiry: now + windowSeconds * 1000 };
        } else {
            // Otherwise, increment the count.
            data.count++;
        }

        // Defer writing back to KV to not block the response.
        c.executionCtx.waitUntil(
            c.env.KV.put(key, JSON.stringify(data), { expirationTtl: windowSeconds })
        );

        if (data.count > limit) {
            const retryAfter = Math.ceil((data.expiry - now) / 1000);
            c.header('Retry-After', String(retryAfter));
            return c.json({ error: 'Too Many Requests' }, 429);
        }

        await next();
    };
};
