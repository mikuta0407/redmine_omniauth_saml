require File.expand_path('../../test_helper', __FILE__)

require Rails.root.join('test/functional/account_controller_test')

class AccountControllerTest
  fixtures :users, :roles

  setup do
    Setting.default_language = 'en'
    Setting['plugin_redmine_omniauth_saml']['enabled'] = true
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = false
    Setting['plugin_redmine_omniauth_saml']['replace_redmine_login'] = false
    configure_saml
  end

  test 'login page shows SAML button only when enabled' do
    Setting['plugin_redmine_omniauth_saml'] =
      Setting['plugin_redmine_omniauth_saml'].merge('enabled' => '0')
    get :login
    assert_select '#saml-login', 0

    Setting['plugin_redmine_omniauth_saml'] =
      Setting['plugin_redmine_omniauth_saml'].merge('enabled' => '1')
    get :login
    assert_select '#saml-login'
  end

  test 'login_with_saml_redirect renders a POST form with origin' do
    get :login_with_saml_redirect, params: { provider: 'saml', origin: '/issues/1' }

    assert_response :success
    assert_select "form[action='/auth/saml']"
    assert_select "input[name='origin'][value='/issues/1']", 1
  end

  test 'login_with_saml_callback redirects after successful login' do
    request.env['omniauth.auth'] = auth_hash(uid: 'admin')

    get :login_with_saml_callback, params: { provider: 'saml' }

    assert_redirected_to '/my/page'
    assert_equal 'admin', User.current.login
  end

  test 'login_with_saml_callback redirects to login after failed login' do
    request.env['omniauth.auth'] = auth_hash(uid: 'non-existent')

    get :login_with_saml_callback, params: { provider: 'saml' }

    assert_redirected_to '/login'
  end

  test 'login_with_saml_callback persists SAML session values' do
    request.env['omniauth.auth'] = auth_hash(uid: 'admin')

    get :login_with_saml_callback, params: { provider: 'saml' }

    assert_redirected_to '/my/page'
    assert session[:logged_in_with_saml]
    assert_equal 'admin', session[:saml_uid]
    assert_equal 'session-123', session[:saml_session_index]
  end

  test 'POST logout redirects to standard SP logout endpoint when SLO is configured' do
    @request.session[:user_id] = 1
    @request.session[:logged_in_with_saml] = true
    @request.session[:saml_uid] = 'admin'
    @request.session[:saml_session_index] = 'session-123'

    post :logout

    assert_redirected_to '/auth/saml/spslo'
    assert_nil session[:logged_in_with_saml]
    assert_equal 'admin', session[:saml_uid]
    assert_equal 'session-123', session[:saml_session_index]
  end

  test 'POST logout falls back to legacy signout_url when standard SLO is unavailable' do
    configure_saml(idp_slo_service_url: nil, signout_url: 'http://idp.example.com/logout?ReturnTo=')
    @request.session[:user_id] = 1
    @request.session[:logged_in_with_saml] = true

    post :logout

    assert_redirected_to 'http://idp.example.com/logout?ReturnTo=http://test.host/'
  end

  test 'legacy SLS alias renders a forwarding form to /auth/:provider/slo' do
    post :legacy_saml_slo, params: { provider: 'saml', SAMLResponse: 'encoded-response', RelayState: '/my/page' }

    assert_response :success
    assert_select "form[action='/auth/saml/slo']"
    assert_select "input[name='SAMLResponse'][value='encoded-response']", 1
    assert_select "input[name='RelayState'][value='/my/page']", 1
  end

  private

  def configure_saml(overrides = {})
    RedmineOmniauthSaml::Base.configure do |config|
      config.saml = saml_options.merge(overrides)
    end
  end

  def saml_options
    {
      assertion_consumer_service_url: 'http://redmine.example.com/auth/saml/callback',
      sp_entity_id: 'http://redmine.example.com/saml/metadata',
      idp_sso_service_url: 'http://idp.example.com/sso',
      idp_slo_service_url: 'http://idp.example.com/slo',
      idp_cert_fingerprint: 'AA:BB:CC',
      attribute_mapping: {
        login: 'uid',
        firstname: 'info.first_name',
        lastname: 'info.last_name',
        mail: 'info.email'
      }
    }
  end

  def auth_hash(overrides = {})
    OmniAuth::AuthHash.new(
      {
        provider: 'saml',
        uid: 'admin',
        info: {
          email: 'admin@example.com',
          first_name: 'Red',
          last_name: 'Mine'
        },
        extra: {
          raw_info: {},
          session_index: 'session-123'
        }
      }.deep_merge(overrides)
    )
  end
end
