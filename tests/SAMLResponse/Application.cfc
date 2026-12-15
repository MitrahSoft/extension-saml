component {
	this.name = "saml-e2e-test";
	this.security.samlsettings = {
		idp: [{ name: "e2e-idp", entityID: "https://idp.e2e/realm", ssoURL: "https://idp.e2e/sso", signcertificate: expandPath( "../SAMLSettings/idp-test.pem" ) }],
		sp: [
			{ name: "e2e-sp", entityId: "e2e-sp-entity", acsURL: "http://localhost:8888/__e2e/acs.cfm", wantassertionssigned: true,
				signkeystorepath: expandPath( "../SAMLSettings/sp-test.p12" ), signkeystorepassword: "changeit", signkeystorealias: "testsp" },
			{ name: "e2e-sp-unsolicited", entityId: "e2e-sp-entity", acsURL: "http://localhost:8888/__e2e/acs.cfm", idpinitiatedsso: true },
			// only used by the test: a key the IdP configuration does not trust
			{ name: "e2e-untrusted", entityId: "untrusted", acsURL: "http://localhost:8888/__e2e/acs.cfm",
				signkeystorepath: expandPath( "../SAMLLogoutRequestProcess/untrusted.p12" ), signkeystorepassword: "changeit", signkeystorealias: "untrusted" }
		]
	};
}
