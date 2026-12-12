<?php

namespace Tests\Feature;

use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

final class LoginPageViewTest extends TestCase
{
    public function test_login_page_uses_same_origin_stylesheet_without_inline_styles_or_scripts(): void
    {
        $stylesheet = public_path('css/auth.css');
        $this->assertFileExists($stylesheet);
        $this->assertNotEmpty(file_get_contents($stylesheet));

        $response = $this->get(route('login'))
            ->assertDontSee('rel="dns-prefetch"', false)
            ->assertDontSee('rel="preconnect"', false);

        $response->assertOk()
            ->assertSee('Identity Service')
            ->assertSee('Administrator sign in')
            ->assertSee('<link rel="stylesheet" href="'.asset('css/auth.css').'">', false)
            ->assertDontSee('<style', false)
            ->assertDontSee('style="', false)
            ->assertDontSee('<script', false)
            ->assertDontSee('class="has-error"', false)
            ->assertDontSee('role="alert"', false);
    }

    public function test_login_page_allows_only_the_configured_external_stylesheet(): void
    {
        $prefix = 'https://static.example.org:8443/identity/';
        config(['app.asset_url' => $prefix]);
        url()->useAssetOrigin($prefix);

        $this->get(route('login'))
            ->assertOk()
            ->assertSee('<link rel="dns-prefetch" href="https://static.example.org:8443">', false)
            ->assertSee('<link rel="preconnect" href="https://static.example.org:8443">', false)
            ->assertSee('<link rel="stylesheet" href="'.$prefix.'css/auth.css">', false)
            ->assertHeader(
                'Content-Security-Policy',
                "default-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'; style-src 'self' ".$prefix.'css/auth.css',
            );
    }

    public function test_login_page_omits_asset_hints_when_preconnect_is_disabled(): void
    {
        $prefix = 'https://static.example.org/identity';
        config(['app.asset_url' => $prefix, 'app.asset_preconnect' => false]);
        url()->useAssetOrigin($prefix);

        $this->get(route('login'))
            ->assertOk()
            ->assertSee('href="'.$prefix.'/css/auth.css"', false)
            ->assertDontSee('rel="dns-prefetch"', false)
            ->assertDontSee('rel="preconnect"', false);
    }

    #[DataProvider('invalidAssetPrefixes')]
    public function test_login_page_omits_asset_hints_for_unsupported_prefixes(string $prefix): void
    {
        config(['app.asset_url' => $prefix]);

        $this->get(route('login'))
            ->assertOk()
            ->assertDontSee('rel="dns-prefetch"', false)
            ->assertDontSee('rel="preconnect"', false)
            ->assertHeader('Content-Security-Policy', "default-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'");
    }

    public static function invalidAssetPrefixes(): array
    {
        return [
            [''],
            ['/identity'],
            ['http://static.example.org'],
            ['https://user@static.example.org'],
            ['https://static.example.org/path?cache=1'],
            ['https://static.example.org/#fragment'],
            ['https://static.example.org:99999'],
            ['https://[::1]:8443/path'],
        ];
    }

    public function test_login_page_renders_accessible_error_state_when_validation_errors_exist(): void
    {
        $response = $this->followingRedirects()
            ->from(route('login'))
            ->post(route('login.store'), [
                'email' => 'not-an-email',
                'password' => 'secret',
            ]);

        $response->assertOk()
            ->assertSee('class="has-error"', false)
            ->assertSee('role="alert"', false)
            ->assertSee('aria-invalid="true"', false)
            ->assertSee('value="not-an-email"', false);
    }
}
