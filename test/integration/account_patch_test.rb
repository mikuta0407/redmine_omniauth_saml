require File.expand_path('../../test_helper', __FILE__)

class AccountPatchTest < ActionDispatch::IntegrationTest
  test 'routes GET /auth/:provider for compatibility' do
    assert_routing(
      { method: :get, path: '/auth/blah' },
      { controller: 'account', action: 'login_with_saml_redirect', provider: 'blah' }
    )
  end

  test 'routes POST /auth/:provider to the OmniAuth passthrough action' do
    assert_routing(
      { method: :post, path: '/auth/blah' },
      { controller: 'account', action: 'login_with_saml_redirect', provider: 'blah' }
    )
  end

  test 'routes callback requests' do
    assert_routing(
      { method: :get, path: '/auth/blah/callback' },
      { controller: 'account', action: 'login_with_saml_callback', provider: 'blah' }
    )
    assert_routing(
      { method: :post, path: '/auth/blah/callback' },
      { controller: 'account', action: 'login_with_saml_callback', provider: 'blah' }
    )
  end

  test 'routes legacy SLO aliases' do
    assert_routing(
      { method: :post, path: '/auth/blah/sls' },
      { controller: 'account', action: 'legacy_saml_slo', provider: 'blah' }
    )
  end

  test 'routes metadata compatibility endpoint' do
    assert_routing(
      { method: :get, path: '/saml/metadata' },
      { controller: 'saml', action: 'metadata' }
    )
  end
end
