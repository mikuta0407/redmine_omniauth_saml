require File.expand_path('../../../test_helper', __FILE__)

class AccountHelperPatchTest < ActionView::TestCase
  include RedmineOmniauthSaml::AccountHelperPatch
  include Redmine::I18n

  def params
    @params ||= {}
  end

  def back_url
    '/projects/example'
  end

  test '#label_for_saml_login uses plugin setting when present' do
    Setting['plugin_redmine_omniauth_saml']['label_login_with_saml'] = 'Log in with SSO'

    assert_equal 'Log in with SSO', label_for_saml_login
  end

  test '#label_for_saml_login falls back to locale' do
    Setting['plugin_redmine_omniauth_saml']['label_login_with_saml'] = ''

    assert_equal l(:label_login_with_saml), label_for_saml_login
  end

  test '#saml_login_origin prefers explicit origin' do
    assert_equal '/issues', saml_login_origin('/issues')
  end

  test '#saml_login_origin falls back to params and back_url' do
    params[:origin] = '/my/page'
    assert_equal '/my/page', saml_login_origin

    params.delete(:origin)
    assert_equal '/projects/example', saml_login_origin
  end
end
