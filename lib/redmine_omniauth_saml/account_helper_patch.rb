require_dependency 'account_helper'

module RedmineOmniauthSaml
  module AccountHelperPatch
    def label_for_saml_login
      RedmineOmniauthSaml.label_login_with_saml.presence || l(:label_login_with_saml)
    end

    def saml_login_origin(default_origin = nil)
      default_origin.presence || params[:origin].presence || params[:back_url].presence || back_url
    end
  end
end

unless AccountHelper.included_modules.include?(RedmineOmniauthSaml::AccountHelperPatch)
  AccountHelper.include(RedmineOmniauthSaml::AccountHelperPatch)
end
