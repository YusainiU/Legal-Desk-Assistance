<?php

namespace Tests\Feature;

use Tests\TestCase;

class PublicWelcomePageTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutVite();
        config(['welcome.demo_url' => null, 'welcome.indexable' => false]);
    }

    public function test_guest_can_view_public_welcome_page(): void
    {
        $this->get(route('welcome'))->assertOk()
            ->assertSee('Your legal practice. Simplified.')
            ->assertSee('Sign in to your workspace')
            ->assertSee('noindex, nofollow')
            ->assertDontSee('Launch live demonstration');
    }

    public function test_public_indexing_and_canonical_subpath(): void
    {
        config(['welcome.indexable' => true, 'app.url' => 'https://example.test/legal-desk-assistance']);
        $response = $this->get(route('welcome'))->assertOk()
            ->assertSee('content="index, follow"', false)
            ->assertSee('rel="canonical" href="https://example.test/legal-desk-assistance/"', false)
            ->assertSee('application/ld+json');

        $this->assertSame(1, preg_match('~<script type="application/ld\\+json">(.*?)</script>~s', $response->getContent(), $matches));
        $schema = json_decode($matches[1], true, 512, JSON_THROW_ON_ERROR);
        $this->assertSame('https://schema.org', $schema['@context']);
        $this->assertSame('SoftwareApplication', $schema['@type']);
        $this->assertSame('https://example.test/legal-desk-assistance/', $schema['url']);
    }

    public function test_https_demo_link_is_displayed_when_configured(): void
    {
        config(['welcome.demo_url' => 'https://demo.example.test/']);
        $this->get(route('welcome'))->assertOk()
            ->assertSee('href="https://demo.example.test/"', false)
            ->assertSee('Launch live demonstration');
    }

    public function test_unsafe_demo_links_are_hidden(): void
    {
        foreach (['javascript:alert(1)', 'http://demo.example.test/', 'https://user:password@demo.example.test/'] as $url) {
            config(['welcome.demo_url' => $url]);
            $this->get(route('welcome'))->assertOk()
                ->assertDontSee('Launch live demonstration')
                ->assertDontSee('Explore live demo');
        }
    }
}
