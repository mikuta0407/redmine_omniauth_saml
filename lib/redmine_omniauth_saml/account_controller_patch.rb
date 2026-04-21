require_dependency 'account_controller'

module RedmineOmniauthSaml
  module AccountControllerPatch
    def login
      if RedmineOmniauthSaml.replace_redmine_login?
        redirect_to controller: 'account', action: 'login_with_saml_redirect', provider: saml_provider, origin: back_url
      else
        super
      end
    end

    def login_with_saml_redirect
      if request.post?
        render plain: 'Not Found', status: :not_found
        return
      end

      @saml_provider = saml_provider
      @saml_origin = params[:origin].presence || params[:back_url].presence || back_url
    end

    def login_with_saml_callback
      auth = request.env['omniauth.auth']
      auth_hash = auth.to_h.with_indifferent_access
      user = User.find_or_create_from_omniauth(auth)

      if user.blank?
        logger.warn "Failed login for '#{auth_hash[:uid]}' from #{request.remote_ip} at #{Time.current.utc}"
        error = l(:notice_account_invalid_credentials).sub(/\.$/, '')
        if saml_settings_enabled? && saml_logout_url(home_url)
          link = self.class.helpers.link_to(l(:text_logout_from_saml), saml_logout_url(home_url), target: '_blank')
          error << ". #{l(:text_full_logout_proposal, :value => link)}"
        end
        if RedmineOmniauthSaml.replace_redmine_login?
          render_error(message: error.html_safe, status: 403)
          return false
        else
          flash[:error] = error
          redirect_to signin_url
        end
      else
        user.update_column(:last_login_on, Time.current)
        params[:back_url] = request.env['omniauth.origin'] unless request.env['omniauth.origin'].blank?
        successful_authentication(user)
        store_saml_session(auth_hash)
      end
    end

    def login_with_saml_failure
      error = params[:message] || 'unknown'
      error = 'error_saml_' + error
      if RedmineOmniauthSaml.replace_redmine_login?
        render_error(message: error.to_sym, status: 500)
        return false
      else
        flash[:error] = l(error.to_sym)
        redirect_to signin_url
      end
    end

    def logout
      if saml_settings_enabled? && session[:logged_in_with_saml] && request.post?
        do_logout_with_saml
      else
        super
      end
    end

    def legacy_saml_slo
      @saml_forward_path = saml_slo_path
      @saml_forward_params = params.to_unsafe_h.slice('SAMLRequest', 'SAMLResponse', 'RelayState').compact

      if @saml_forward_params.empty?
        redirect_to home_url
      else
        render :legacy_saml_slo
      end
    end

    private

    def do_logout_with_saml
      if standard_saml_logout_supported?
        preserved_session = {
          saml_uid: session[:saml_uid],
          saml_session_index: session[:saml_session_index]
        }

        saml_logout_user
        session[:saml_uid] = preserved_session[:saml_uid]
        session[:saml_session_index] = preserved_session[:saml_session_index]

        redirect_to standard_saml_sign_out_path
      elsif saml_logout_url(home_url)
        saml_logout_user
        redirect_to saml_logout_url(home_url)
      else
        saml_logout_user
        redirect_to home_url
      end
    end

    def saml_logout_user
      logout_user
      reset_session
    end

    def saml_settings
      RedmineOmniauthSaml.settings_hash
    end

    def omniauth_saml_settings
      RedmineOmniauthSaml.configured_saml
    end

    def saml_settings_enabled?
      RedmineOmniauthSaml.enabled?
    end

    def saml_provider
      params[:provider].presence || 'saml'
    end

    def saml_slo_path
      "/auth/#{saml_provider}/slo"
    end

    def standard_saml_sign_out_path
      "/auth/#{saml_provider}/spslo"
    end

    def standard_saml_logout_supported?
      omniauth_saml_settings[:idp_slo_service_url].present? &&
        session[:saml_uid].present? &&
        session[:saml_session_index].present?
    end

    def store_saml_session(auth)
      session[:logged_in_with_saml] = true
      session[:saml_uid] = auth[:uid]
      session[:saml_session_index] = auth.dig(:extra, :session_index) ||
        auth.dig(:extra, :response_object)&.sessionindex
    end

    def saml_logout_url(service = nil)
      logout_uri = RedmineOmniauthSaml.configured_saml[:signout_url]
      return if logout_uri.blank?

      logout_uri += service.to_s unless service.blank?
      logout_uri
    end
  end
end

unless AccountController.ancestors.include?(RedmineOmniauthSaml::AccountControllerPatch)
  AccountController.prepend(RedmineOmniauthSaml::AccountControllerPatch)
  AccountController.skip_before_action :verify_authenticity_token, only: %i[login_with_saml_callback legacy_saml_slo]
end
