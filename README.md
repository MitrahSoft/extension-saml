# Lucee SAML Extension

SAML 2.0 Single Sign-On and Single Logout for Lucee.

## Requirements

- Java 11 or newer
- Maven 3
- Lucee 7.0.0.110 or newer

## 1. Build

The build compiles against the Lucee core jar, which is not in the repository (it is about 60 MB).
Download a Lucee 7 jar (`lucee-<version>.jar`, 7.0.0.110 or newer) from
[download.lucee.org](https://download.lucee.org) or Maven Central (`org.lucee:lucee`) and put it in
`source/java/libs/`. It is only used for compiling and is not packaged into the extension.

```
mvn clean package
```

This creates `target/saml-extension-<version>.lex`.

To build for an older Lucee, set the minimum core version, for example:

```
mvn clean package -DluceeCoreVersion=6.2.0.0
```

## 2. Install

Use one of these:

- Copy the `.lex` file to `{lucee-server}/deploy/`. Lucee installs it within a minute.
- Or, in the Lucee Administrator, go to **Extensions > Applications** and upload the `.lex` file.

## 3. Configure

Define an IdP (your login server, e.g. Keycloak, Entra ID, Okta) and an SP (your application).

**Option A: Lucee Administrator**

Go to **Security > IDP Configuration** and **Security > SP Configuration**. To register your
application with the IdP, download the SP metadata from the SP Configuration page.

**Option B: Application.cfc**

```cfml
component {
	this.name = "myapp";
	this.sessionManagement = true;

	this.security.samlsettings = {
		idp: [{
			name: "myidp",
			entityID: "https://idp.example.com/metadata",
			ssoURL: "https://idp.example.com/sso",
			sloURL: "https://idp.example.com/slo",
			signcertificate: expandPath( "./idp.pem" )
		}],
		sp: [{
			name: "mysp",
			entityId: "https://app.example.com/sp",
			acsURL: "https://app.example.com/acs.cfm",
			sloURL: "https://app.example.com/slo.cfm"
		}]
	};
}
```

## 4. Use

**login.cfm**: sends the user to the IdP.

```cfml
InitSAMLAuthRequest({ idp: { name: "myidp" }, sp: { name: "mysp" } });
```

**acs.cfm**: the IdP posts the login result here.

```cfml
result = ProcessSAMLResponse( "myidp", "mysp" );
if ( result.AUTHENTICATED ) {
	sessionRotate();
	session.user = result.NAMEID;
}
```

**logout.cfm**: logs the user out at the IdP.

```cfml
structDelete( session, "user" );
InitSAMLLogoutRequest({ idp: { name: "myidp" }, sp: { name: "mysp" } });
```

**slo.cfm**: handles logout messages from the IdP.

```cfml
if ( IsSAMLLogoutRequest() ) {
	req = ProcessSAMLLogoutRequest( "myidp", "mysp" );
	structDelete( session, "user" );
	SendSAMLLogoutResponse( req.SESSIONINDEX, "myidp", "mysp" );
}
else if ( IsSAMLLogoutResponse() ) {
	ProcessSAMLResponse( "myidp", "mysp" );
}
```

## 5. Run the tests

The tests run with [script-runner](https://github.com/lucee/script-runner) and the Lucee test suite.
You need a checkout of [lucee/Lucee](https://github.com/lucee/Lucee) and of script-runner.

```
mvn clean package
export testLabels=saml
export testAdditional=/path/to/extension-saml/tests
ant -buildfile /path/to/script-runner/build.xml \
    -DluceeVersionQuery=7.0/stable/jar \
    -Dwebroot=/path/to/lucee/test \
    -Dexecute=/bootstrap-tests.cfm \
    -DextensionDir=/path/to/extension-saml/target
```

## License

Copyright (C) 2026 MitrahSoft

This library is free software; you can redistribute it and/or modify it under the terms of the
GNU Lesser General Public License as published by the Free Software Foundation; either version 2.1
of the License, or (at your option) any later version. See [License.txt](License.txt).

## Trademarks

SAML and Security Assertion Markup Language are trademarks of OASIS, the open standards consortium
where the SAML specification is owned and developed. Adobe and ColdFusion are trademarks of Adobe Inc.

This project is independent. It is not affiliated with, endorsed by, or supported by Adobe or OASIS.
Compatibility with Adobe ColdFusion is based only on Adobe's public documentation.
