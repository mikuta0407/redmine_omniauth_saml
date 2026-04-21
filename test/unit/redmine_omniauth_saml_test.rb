require File.expand_path('../../test_helper', __FILE__)

class RedmineOmniAuthSAMLTest < ActiveSupport::TestCase
  setup do
    Setting['plugin_redmine_omniauth_saml']['enabled'] = true
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = false
    Setting['plugin_redmine_omniauth_saml']['replace_redmine_login'] = false
    Setting['plugin_redmine_omniauth_saml']['label_login_with_saml'] = ''
  end

  test '#enabled? casts string settings to booleans' do
    Setting['plugin_redmine_omniauth_saml']['enabled'] = '0'
    assert_not RedmineOmniauthSaml.enabled?

    Setting['plugin_redmine_omniauth_saml']['enabled'] = '1'
    assert RedmineOmniauthSaml.enabled?
  end

  test '#settings_hash returns all needed attributes' do
    %w[enabled onthefly_creation replace_redmine_login label_login_with_saml].each do |key|
      assert RedmineOmniauthSaml.settings_hash.key?(key), "Expected key #{key} not present in settings_hash"
    end
  end

  test '#onthefly_creation? is false when plugin is disabled' do
    Setting['plugin_redmine_omniauth_saml']['enabled'] = false
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = '1'

    assert_not RedmineOmniauthSaml.onthefly_creation?
  end

  test '#onthefly_creation? is true when enabled' do
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = '1'

    assert RedmineOmniauthSaml.onthefly_creation?
  end

  test '#replace_redmine_login? casts to boolean' do
    Setting['plugin_redmine_omniauth_saml']['replace_redmine_login'] = '1'

    assert RedmineOmniauthSaml.replace_redmine_login?
  end

  test '#label_login_with_saml returns configured label' do
    Setting['plugin_redmine_omniauth_saml']['label_login_with_saml'] = '1234'

    assert_equal '1234', RedmineOmniauthSaml.label_login_with_saml
  end

  test 'legacy SAML options are normalized for maintained omniauth-saml' do
    RedmineOmniauthSaml::Base.configure do |config|
      config.saml = legacy_saml_options
    end

    configured = RedmineOmniauthSaml.configured_saml

    assert_equal legacy_saml_options[:issuer], configured[:sp_entity_id]
    assert_equal legacy_saml_options[:idp_sso_target_url], configured[:idp_sso_service_url]
    assert_equal legacy_saml_options[:idp_slo_target_url], configured[:idp_slo_service_url]
    assert_equal '/', configured[:slo_default_relay_state]
    assert_equal [:post], OmniAuth.config.allowed_request_methods
    assert_equal 'uid', configured[:attribute_mapping][:login]
  end

  private

  def legacy_saml_options
    {
      assertion_consumer_service_url: 'http://redmine.example.com/auth/saml/callback',
      issuer: 'http://redmine.example.com/saml/metadata',
      idp_sso_target_url: 'http://idp.example.com/sso',
      idp_slo_target_url: 'http://idp.example.com/slo',
      idp_cert_fingerprint: 'AA:BB:CC',
      attribute_mapping: {
        login: 'uid',
        firstname: 'info.first_name',
        lastname: 'info.last_name',
        mail: 'info.email'
      }
    }
  end
end
