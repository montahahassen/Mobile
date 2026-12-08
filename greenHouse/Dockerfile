
FROM php:8.4-cli

RUN apt-get update && apt-get install -y \
    unzip \
    libpq-dev \
    && docker-php-ext-install pdo_pgsql \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /app

COPY . .
RUN touch .env

ENV APP_ENV=prod
ENV APP_DEBUG=0

RUN composer install \
    --no-dev \
    --no-interaction \
    --prefer-dist \
    --optimize-autoloader \
    --no-scripts

EXPOSE 10000
CMD ["sh", "-c", "php bin/console cache:clear && php bin/console doctrine:migrations:migrate --no-interaction && php -S 0.0.0.0:${PORT:-10000} -t public"]