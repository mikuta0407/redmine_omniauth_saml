require File.expand_path('../../../test_helper', __FILE__)

class UserPatchTest < ActiveSupport::TestCase
  setup do
    Setting['plugin_redmine_omniauth_saml']['enabled'] = true
    configure_saml
  end

  test 'find_or_create_from_omniauth finds an existing user by login' do
    user = User.new(firstname: 'name', lastname: 'last', mail: 'mail@example.net')
    user.login = 'login'
    assert user.save

    assert_not_nil User.find_or_create_from_omniauth(auth_hash(uid: 'login'))
  end

  test 'find_or_create_from_omniauth returns nil when on-the-fly creation is disabled' do
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = false

    assert_nil User.find_or_create_from_omniauth(auth_hash(uid: 'not_existent'))
  end

  test 'find_or_create_from_omniauth creates a user when on-the-fly creation is enabled' do
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = true

    user = User.find_or_create_from_omniauth(auth_hash(uid: 'new'))

    assert_not_nil user
    assert_in_delta Time.current, user.created_on, 1
  end

  test 'find_or_create_from_omniauth maps single-level attributes' do
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = true

    user = User.find_or_create_from_omniauth(auth_hash(uid: 'new'))

    assert_not_nil user
    assert_equal 'new', user.login
    assert_equal 'first name', user.firstname
    assert_equal 'last name', user.lastname
    assert_equal 'new@example.com', user.mail
  end

  test 'find_or_create_from_omniauth maps nested attributes' do
    Setting['plugin_redmine_omniauth_saml']['onthefly_creation'] = true
    configure_saml(
      attribute_mapping: {
        login: 'one.two.three.four.levels.username',
        firstname: 'one.two.three.four.levels.first_name',
        lastname: 'one.two.three.four.levels.last_name',
        mail: 'one.two.three.four.levels.personal_email'
      }
    )

    real_attributes = {
      'username' => 'new',
      'first_name' => 'first name',
      'last_name' => 'last name',
      'personal_email' => 'mail@example.com'
    }
    auth = { 'one' => { 'two' => { 'three' => { 'four' => { 'levels' => real_attributes } } } } }

    user = User.find_or_create_from_omniauth(auth)

    assert_not_nil user
    assert_equal real_attributes['username'], user.login
    assert_equal real_attributes['first_name'], user.firstname
    assert_equal real_attributes['last_name'], user.lastname
    assert_equal real_attributes['personal_email'], user.mail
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
        uid: 'login',
        info: {
          email: 'new@example.com',
          first_name: 'first name',
          last_name: 'last name'
        },
        extra: {
          raw_info: {},
          session_index: 'session-123'
        }
      }.deep_merge(overrides)
    )
  end
end
