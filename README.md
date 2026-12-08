# x-api

Use this package when a program posts a video on an account of X by itself. It builds the address where a person signs in with X (OAuth 2.0 with PKCE), exchanges the code for tokens and refreshes them, reads the signed-in account, uploads a video in parts, posts it with text, and lists the account's own recent posts. It goes out on an `HTTP.Client` you give it and keeps nothing between calls.

## Laws

- Every call goes to the X API v2 at `api.x.com/2`; consent goes to `x.com/i/oauth2/authorize`.
- `consent(state:redirect:scopes:verifier:)` joins the scopes with spaces and sends the SHA-256 of `verifier` in base64url (PKCE, method S256); only `verifier` takes the code.
- The token endpoint gets a form with the app's id and secret as Basic authorization, as for a confidential client. X gives a new refresh token with every refresh, and the one it replaces is spent.
- Every other call sends its token in the Authorization header as `Bearer`, never in an address.
- `initialize`, `append`, `finalize` and `status` upload media in parts of at most 8 MB; a part goes as `multipart/form-data`. Processing states are X's own words, kept as strings.
- `post(_:media:access:)` gives the post's id; `X.API.Post.address` is its address on X.
- `posts(of:since:count:access:)` gives the account's own posts with the keys of their media, so a caller finds a post it made before.
- An answer outside 2xx is `Error.refused` with the status and X's title and detail, or its OAuth error and description.
