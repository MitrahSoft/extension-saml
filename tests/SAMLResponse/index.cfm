<cfscript>
	setting showdebugoutput=false;
	content reset=true type="text/plain";
	B = "org.lucee.saml.extension";
	store = createObject( "java", "org.lucee.extension.saml.message.RequestStore", B );
	sigUtil = createObject( "java", "org.lucee.extension.saml.message.SignatureUtil", B );
	xmlUtil = createObject( "java", "org.lucee.extension.saml.util.XMLUtil", B );
	spCfg = createObject( "java", "org.lucee.extension.saml.config.SAMLSettings", B ).load( getPageContext() ).getSP( "e2e-sp" );
	key = createObject( "java", "org.lucee.extension.saml.util.KeystoreUtil", B ).getSigningKey( spCfg );
	untrustedKey = createObject( "java", "org.lucee.extension.saml.util.KeystoreUtil", B ).getSigningKey(
		createObject( "java", "org.lucee.extension.saml.config.SAMLSettings", B ).load( getPageContext() ).getSP( "e2e-untrusted" ) );

	function iso( d ) { return dateTimeFormat( dateConvert( "local2utc", d ), "yyyy-mm-dd'T'HH:nn:ss'Z'" ); }

	/** builds a SAML Response like Keycloak does, signs the assertion (and optionally the response) */
	function buildResponse( struct o = {} ) {
		var reqId = o.reqId ?: "";
		var now = now();
		var aid = "_a" & replace( createUUID(), "-", "", "all" );
		var rid = "_r" & replace( createUUID(), "-", "", "all" );
		var x = '<samlp:Response xmlns:samlp="urn:oasis:names:tc:SAML:2.0:protocol" xmlns:saml="urn:oasis:names:tc:SAML:2.0:assertion" ID="#rid#" Version="2.0" IssueInstant="#iso(now)#" Destination="#o.destination ?: 'http://localhost:8888/__e2e/acs.cfm'#"'
			& ( len( reqId ) ? ' InResponseTo="#reqId#"' : '' ) & '>'
			& '<saml:Issuer>https://idp.e2e/realm</saml:Issuer>'
			& '<samlp:Status><samlp:StatusCode Value="#o.status ?: 'urn:oasis:names:tc:SAML:2.0:status:Success'#"/></samlp:Status>'
			& '<saml:Assertion ID="#aid#" Version="2.0" IssueInstant="#iso(now)#">'
			& '<saml:Issuer>#o.issuer ?: "https://idp.e2e/realm"#</saml:Issuer>'
			& '<saml:Subject><saml:NameID Format="urn:oasis:names:tc:SAML:1.1:nameid-format:unspecified">alice</saml:NameID>'
			& '<saml:SubjectConfirmation Method="urn:oasis:names:tc:SAML:2.0:cm:bearer"><saml:SubjectConfirmationData Recipient="http://localhost:8888/__e2e/acs.cfm" NotOnOrAfter="#iso( dateAdd( 'n', o.validMinutes ?: 5, now ) )#"'
			& ( len( reqId ) ? ' InResponseTo="#reqId#"' : '' ) & '/></saml:SubjectConfirmation></saml:Subject>'
			& '<saml:Conditions NotBefore="#iso( dateAdd( 'n', -1, now ) )#" NotOnOrAfter="#iso( dateAdd( 'n', o.validMinutes ?: 5, now ) )#"><saml:AudienceRestriction><saml:Audience>#o.audience ?: "e2e-sp-entity"#</saml:Audience></saml:AudienceRestriction></saml:Conditions>'
			& '<saml:AuthnStatement AuthnInstant="#iso(now)#" SessionIndex="sess-123"/>'
			& '<saml:AttributeStatement>'
			& '<saml:Attribute Name="email"><saml:AttributeValue>alice@example.com</saml:AttributeValue></saml:Attribute>'
			& '<saml:Attribute Name="Role"><saml:AttributeValue>admin</saml:AttributeValue></saml:Attribute>'
			& '<saml:Attribute Name="Role"><saml:AttributeValue>user</saml:AttributeValue></saml:Attribute>'
			& '</saml:AttributeStatement></saml:Assertion></samlp:Response>';

		var dbf = createObject( "java", "javax.xml.parsers.DocumentBuilderFactory" ).newInstance();
		dbf.setNamespaceAware( true );
		var doc = dbf.newDocumentBuilder().parse( createObject( "java", "org.xml.sax.InputSource" ).init( createObject( "java", "java.io.StringReader" ).init( x ) ) );
		var resp = doc.getDocumentElement();
		resp.setIdAttribute( "ID", true );
		var assertion = resp.getElementsByTagNameNS( "urn:oasis:names:tc:SAML:2.0:assertion", "Assertion" ).item( 0 );
		assertion.setIdAttribute( "ID", true );
		var k = ( o.untrusted ?: false ) ? untrustedKey : key;
		if ( o.signAssertion ?: true ) sigUtil.signEnveloped( assertion, assertion.getElementsByTagNameNS( "urn:oasis:names:tc:SAML:2.0:assertion", "Issuer" ).item( 0 ), k );
		if ( o.signResponse ?: false ) sigUtil.signEnveloped( resp, resp.getElementsByTagNameNS( "urn:oasis:names:tc:SAML:2.0:assertion", "Issuer" ).item( 0 ), k );
		var out = xmlUtil.toString( doc, false, false );
		if ( len( o.tamper ?: "" ) ) out = replace( out, ">alice<", ">" & o.tamper & "<" );
		// signature wrapping: a second element with the ID of the response
		if ( o.duplicateId ?: false ) out = replace( out, "</samlp:Response>", '<samlp:Extensions><saml:Assertion ID="#rid#"/></samlp:Extensions></samlp:Response>' );
		return out;
	}

	function run( label, struct o = {}, sp = "e2e-sp", boolean registerRequest = true ) {
		var reqId = "";
		if ( registerRequest ) {
			reqId = o.reqId ?: "_req" & replace( createUUID(), "-", "", "all" );
			if ( !( o.reuse ?: false ) ) store.put( reqId, "e2e-idp", o.registerFor ?: sp, 600 );
		}
		o.reqId = reqId;
		structDelete( form, "SAMLResponse" );
		structDelete( url, "SAMLResponse" );
		form.SAMLResponse = o.payload ?: toBase64( o.xml ?: buildResponse( o ), "utf-8" );
		form.RelayState = o.relayState ?: "secure.cfm";
		if ( o.alsoUrl ?: false ) url.SAMLResponse = form.SAMLResponse;
		try {
			var r = ProcessSAMLResponse( "e2e-idp", sp );
			writeOutput( "#label# -> AUTHENTICATED=#r.AUTHENTICATED#"
				& ( r.AUTHENTICATED ? " NAMEID=#r.NAMEID# SESSIONINDEX=#r.SESSIONINDEX# RELAYSTATE=#r.RELAYSTATE# ATTRIBUTES=#serializeJSON( r.ATTRIBUTES )#" : " STATUS=#r.STATUSCODE#" ) & chr( 10 ) );
		}
		catch ( any e ) {
			writeOutput( "#label# -> REJECTED: #e.message#" & chr( 10 ) );
		}
		return reqId;
	}

	id = run( "1 valid signed assertion           " );
	run( "2 replay of the same response       ", { reqId: id, reuse: true } );
	run( "3 NameID changed after signing      ", { tamper: "admin" } );
	run( "4 unsigned response                 ", { signAssertion: false } );
	run( "5 only response signed (wantAssertionsSigned)", { signAssertion: false, signResponse: true } );
	run( "6 wrong audience                    ", { audience: "other-app" } );
	run( "7 wrong issuer                      ", { issuer: "https://evil.example" } );
	run( "8 wrong destination                 ", { destination: "http://evil/acs.cfm" } );
	run( "9 expired assertion                 ", { validMinutes: -10 } );
	run( "10 unknown request (not sent by us) ", { reqId: "_never-sent", reuse: true } );
	run( "11 unsolicited, IdP-initiated off   ", {}, "e2e-sp", false );
	run( "12 unsolicited, IdP-initiated on    ", {}, "e2e-sp-unsolicited", false );
	run( "13 IdP status AuthnFailed           ", { status: "urn:oasis:names:tc:SAML:2.0:status:Responder" } );
	run( "14 response + assertion signed      ", { signResponse: true } );

	// IdP initiated: the same response twice (no request to use up, the assertion ID must be remembered)
	unsolicited = buildResponse( {} );
	run( "15 unsolicited response             ", { xml: unsolicited }, "e2e-sp-unsolicited", false );
	run( "16 unsolicited response replayed    ", { xml: unsolicited }, "e2e-sp-unsolicited", false );
	run( "17 form field and URL parameter     ", { alsoUrl: true } );
	run( "18 SAMLResponse sent twice          ", { payload: toBase64( buildResponse( {} ), "utf-8" ) & "," & toBase64( buildResponse( {} ), "utf-8" ) } );
	run( "19 DOCTYPE / external entity        ", { payload: toBase64( '<?xml version="1.0"?><!DOCTYPE r [<!ENTITY x SYSTEM "file:///etc/passwd">]><samlp:Response xmlns:samlp="urn:oasis:names:tc:SAML:2.0:protocol">&x;</samlp:Response>', "utf-8" ) } );
	run( "20 invalid base64                   ", { payload: "%%%not-base64%%%" } );
	// a response to a request of another SP must not use that request up
	otherReq = "_req" & replace( createUUID(), "-", "", "all" );
	run( "21 request of another SP            ", { reqId: otherReq, registerFor: "e2e-sp-unsolicited" } );
	run( "22 same request, right SP           ", { reqId: otherReq, reuse: true }, "e2e-sp-unsolicited" );
	run( "23 duplicate ID (wrapping)          ", { duplicateId: true } );
	run( "24 signed with an untrusted key     ", { untrusted: true } );
	run( "25 RelayState sent twice            ", { relayState: [ "/a", "/b" ] } );
</cfscript>
