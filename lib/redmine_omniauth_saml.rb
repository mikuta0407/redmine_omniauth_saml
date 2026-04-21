require 'omniauth'

module RedmineOmniauthSaml
  BOOLEAN = ActiveModel::Type::Boolean.new

  class << self
    def settings_hash
      Setting['plugin_redmine_omniauth_saml'] || {}
    end

    def enabled?
      boolean_setting('enabled')
    end

    def onthefly_creation?
      enabled? && boolean_setting('onthefly_creation')
    end

    def replace_redmine_login?
      enabled? && boolean_setting('replace_redmine_login')
    end

    def label_login_with_saml
      settings_hash['label_login_with_saml']
    end

    def user_attributes_from_saml(omniauth)
      Base.user_attributes_from_saml(omniauth)
    end

    def configured_saml
      Base.configured_saml
    end

    def on_login_callback
      Base.on_login_callback
    end

    private

    def boolean_setting(key)
      BOOLEAN.cast(settings_hash[key])
    end
  end

  class Base
    REQUIRED_ATTRIBUTE_MAPPING = %i[login firstname lastname mail].freeze
    REQUIRED_OPTIONS = %i[
      assertion_consumer_service_url
      sp_entity_id
      idp_sso_service_url
      attribute_mapping
    ].freeze

    class << self
      def saml
        @saml
      end

      def on_login(&block)
        @on_login_callback = block
      end

      def on_login_callback
        @on_login_callback ||= nil
      end

      def saml=(val)
        @validated_configuration = false
        @saml = HashWithIndifferentAccess.new(normalize_saml_options(val))
      end

      def configured_saml
        raise_configure_exception unless validated_configuration?

        saml
      end

      def configure(&block)
        raise_configure_exception if block.nil?

        yield self
        validate_configuration!
      end

      def user_attributes_from_saml(omniauth)
        HashWithIndifferentAccess.new.tap do |attributes|
          required_attribute_mapping.each do |attribute|
            mapping = configured_saml[:attribute_mapping][attribute]
            attributes[attribute] = extract_omniauth_value(omniauth, mapping)
          end
        end
      end

      private

      def validated_configuration?
        @validated_configuration ||= false
      end

      def required_attribute_mapping
        REQUIRED_ATTRIBUTE_MAPPING
      end

      def validate_configuration!
        REQUIRED_OPTIONS.each do |key|
          raise "Redmine::OmiauthSAML.configure requires saml.#{key} to be set" unless saml[key]
        end

        unless saml[:idp_cert_fingerprint] || saml[:idp_cert] || saml[:idp_cert_multi]
          raise 'Redmine::OmiauthSAML.configure requires saml.idp_cert_fingerprint, saml.idp_cert, or saml.idp_cert_multi to be set'
        end

        required_attribute_mapping.each do |key|
          raise "Redmine::OmiauthSAML.configure requires saml.attribute_mapping[#{key}] to be set" unless saml[:attribute_mapping][key]
        end

        raise 'Redmine::OmiauthSAML on_login must be a Proc only' if on_login_callback && !on_login_callback.is_a?(Proc)

        @validated_configuration = true
        configure_omniauth_saml_middleware
      end

      def raise_configure_exception
        raise 'RedmineOmniauthSaml must be configured from an initializer. See README of redmine_omniauth_saml for instructions'
      end

      def configure_omniauth_saml_middleware
        return if @omniauth_middleware_configured

        OmniAuth.config.allowed_request_methods = [:post]
        OmniAuth.config.silence_get_warning = true if OmniAuth.config.respond_to?(:silence_get_warning=)
        OmniAuth.config.request_validation_phase =
          OmniAuth::AuthenticityTokenProtection.new(key: :_csrf_token)

        saml_options = configured_saml.deep_dup
        begin
          Rails.application.config.middleware.use ::OmniAuth::Builder do
            provider :saml, saml_options
          end
        rescue FrozenError
          return
        end

        @omniauth_middleware_configured = true
      end

      def normalize_saml_options(raw_options)
        options = (raw_options || {}).deep_symbolize_keys

        options[:sp_entity_id] ||= options.delete(:issuer)
        options[:idp_sso_service_url] ||= options.delete(:idp_sso_target_url)
        options[:idp_slo_service_url] ||= options.delete(:idp_slo_target_url)
        options[:attribute_mapping] = normalize_attribute_mapping(options[:attribute_mapping])
        options[:attribute_statements] = normalize_attribute_statements(options[:attribute_statements])
        options[:slo_default_relay_state] ||= '/'

        options
      end

      def normalize_attribute_mapping(mapping)
        HashWithIndifferentAccess.new(mapping || {}).symbolize_keys
      end

      def normalize_attribute_statements(statements)
        return unless statements

        statements.each_with_object({}) do |(key, value), normalized|
          normalized[key.to_sym] = Array(value)
        end
      end

      def extract_omniauth_value(source, path)
        path.to_s.split('.').reduce(source) do |memo, segment|
          break if memo.nil?

          value = read_nested_value(memo, segment)
          value.is_a?(Array) ? value.first : value
        end
      end

      def read_nested_value(source, key)
        if source.respond_to?(:[])
          source[key] || source[key.to_sym] || source[key.to_s]
        elsif source.respond_to?(key)
          source.public_send(key)
        end
      end
    end
  end
end
