import { defineConfig } from 'vite';
import laravel from 'laravel-vite-plugin';

export default defineConfig({
    publicDir: false,
    plugins: [
        laravel({
            input: ['resources/css/auth.css'],
            refresh: false,
        }),
    ],
});
