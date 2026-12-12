<?php

namespace App\Support;

final class AssetOrigin
{
    public static function fromPrefix(mixed $prefix): ?string
    {
        if (! is_string($prefix) || ! filter_var($prefix, FILTER_VALIDATE_URL)) {
            return null;
        }

        // Match only the HTTPS host, optional port and simple path allowed by the stylesheet CSP.
        if (! preg_match('~\A(https://[a-z0-9.-]+(?::[0-9]+)?)(?:/[a-z0-9._/-]*)?\z~i', $prefix, $matches)) {
            return null;
        }

        return $matches[1];
    }
}
