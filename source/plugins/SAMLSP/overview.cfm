<cfscript>
	adminApi = new org.lucee.extension.saml.SAMLAdmin( session[ "password" & request.adminType ], request.adminType );
	sps = adminApi.listSpMetadata();
	messages = { saved: "Service provider [{item}] saved.", deleted: "Service provider [{item}] deleted." };
</cfscript>
<cfoutput>
<cfif len( req.error ?: "" )>
	<div class="error" style="color:##c00;border:1px solid ##c00;padding:8px;margin-bottom:10px;">#encodeForHTML( req.error )#</div>
<cfelseif structKeyExists( messages, req.msg ?: "" )>
	<div style="color:##286f00;border:1px solid ##5cb85c;background:##eef8e9;padding:8px;margin-bottom:10px;">#encodeForHTML( replace( messages[ req.msg ], "{item}", req.item ?: "" ) )#</div>
</cfif>

<h2>Service Providers</h2>
<cfif arrayLen( sps )>
	<table class="maintbl">
		<thead>
			<tr>
				<th>Name</th>
				<th>Entity Id</th>
				<th>ACS URL</th>
				<th>Signing</th>
				<th width="1%"></th>
			</tr>
		</thead>
		<tbody>
		<cfloop array="#sps#" item="sp">
			<tr>
				<td><a href="#action( 'edit', 'name=' & urlEncodedFormat( sp.name ) )#"><b>#encodeForHTML( sp.name )#</b></a>
					<cfif len( sp.description ?: "" )><br><span class="comment">#encodeForHTML( sp.description )#</span></cfif></td>
				<td>#encodeForHTML( sp.entityId ?: "" )#</td>
				<td>#encodeForHTML( sp.acsURL ?: "" )# <span class="comment">(#encodeForHTML( sp.acsBinding ?: "" )#)</span></td>
				<td>#( sp.signRequests ?: false ) ? "requests signed" : "-"#<cfif sp.wantAssertionsSigned ?: false><br><span class="comment">wants signed assertions</span></cfif></td>
				<td nowrap="nowrap">
					<form method="post" action="#action( 'delete' )#" style="display:inline" onsubmit="return confirm('Delete service provider #encodeForJavaScript( sp.name )#?');">
						<input type="hidden" name="name" value="#encodeForHTMLAttribute( sp.name )#">
						<a class="button" href="#action( 'edit', 'name=' & urlEncodedFormat( sp.name ) )#">Edit</a>
						<a class="button" href="#action( 'metadata', 'name=' & urlEncodedFormat( sp.name ) )#">Metadata</a>
						<input type="submit" class="button" value="Delete">
					</form>
				</td>
			</tr>
		</cfloop>
		</tbody>
	</table>
<cfelse>
	<p>No service providers are defined yet.</p>
</cfif>
<br>
<a class="button submit" href="#action( 'edit' )#">Add Service Provider</a>
</cfoutput>
