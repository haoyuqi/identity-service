FROM node:24-bookworm-slim AS assets

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

COPY vite.config.js ./
COPY resources ./resources
RUN npm run build

FROM composer:2 AS composer

FROM php:8.4-apache

RUN php -r 'if (PHP_VERSION_ID < 80427) { fwrite(STDERR, "PHP 8.4.27 or newer is required." . PHP_EOL); exit(1); }'

ENV APACHE_DOCUMENT_ROOT=/var/www/html/public

RUN apt-get update \
    && apt-get install --no-install-recommends --yes libonig-dev libpq-dev unzip \
    && docker-php-ext-install mbstring pdo_pgsql \
    && pecl install redis-6.2.0 \
    && docker-php-ext-enable redis \
    && a2enmod rewrite headers \
    && sed -i 's/^Listen 80$/Listen 8080/' /etc/apache2/ports.conf \
    && rm -rf /var/lib/apt/lists/*

COPY --from=composer /usr/bin/composer /usr/local/bin/composer
COPY docker/apache-vhost.conf /etc/apache2/sites-available/000-default.conf

WORKDIR /var/www/html

COPY composer.json composer.lock ./
RUN composer install \
    --no-dev \
    --no-interaction \
    --no-progress \
    --no-scripts \
    --prefer-dist \
    --no-autoloader

ARG ASSET_URL=
ARG ASSET_PRECONNECT=true
ARG ASSET_BROTLI=true
ENV ASSET_URL=${ASSET_URL} ASSET_PRECONNECT=${ASSET_PRECONNECT}

# Keep the deflate module, but replace Debian's broad text filter with the CSS chain in the vhost.
RUN rm /etc/apache2/mods-enabled/deflate.conf \
    && case "$ASSET_BROTLI" in \
        true) a2enmod brotli ;; \
        false) ;; \
        *) echo "ASSET_BROTLI must be true or false" >&2; exit 1 ;; \
    esac

COPY . .
COPY --from=assets /app/public/build ./public/build

RUN composer dump-autoload --no-dev --classmap-authoritative --no-scripts \
    && php artisan package:discover --ansi \
    && sed -i 's#^PidFile .*#PidFile /tmp/apache2.pid#' /etc/apache2/apache2.conf \
    && mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs \
    && chown -R www-data:www-data storage bootstrap/cache public/build /var/run/apache2 /var/lock/apache2 /var/log/apache2

USER www-data

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD php -r 'exit(@file_get_contents("http://127.0.0.1:8080/up") === false ? 1 : 0);'

CMD ["apache2-foreground"]
