RedmineOmniauthSaml::Base.configure do |config|
  config.saml = {
    assertion_consumer_service_url: 'https://redmine.example.com/auth/saml/callback',
    sp_entity_id: 'https://redmine.example.com/saml/metadata',
    single_logout_service_url: 'https://redmine.example.com/auth/saml/slo',
    idp_sso_service_url: 'https://idp.example.com/sso',
    idp_slo_service_url: 'https://idp.example.com/slo',
    idp_cert_fingerprint: 'certificate fingerprint',
    # Alternatively, specify the full certificate:
    # idp_cert: "-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----",
    name_identifier_format: 'urn:oasis:names:tc:SAML:2.0:nameid-format:persistent',
    uid_attribute: 'uid',
    attribute_statements: {
      email: ['mail', 'email'],
      first_name: ['givenName', 'first_name'],
      last_name: ['sn', 'last_name']
    },
    attribute_mapping: {
      login: 'uid',
      mail: 'info.email',
      firstname: 'info.first_name',
      lastname: 'info.last_name'
    }
  }

  config.on_login do |omniauth_hash, user|
    # Implement any hook you want here.
  end
end
