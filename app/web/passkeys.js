// Passkey (WebAuthn) bridge for the Folding Table web app.
//
// The Dart side passes the server's options as JSON and gets the browser's
// answer back as JSON, with every binary field as base64url. Nothing here
// talks to the network; it only asks the browser (and the player's passkey
// provider) to make or use a passkey.
(function () {
  'use strict';

  function toBytes(b64u) {
    const b64 = b64u.replace(/-/g, '+').replace(/_/g, '/');
    const pad = b64 + '==='.slice((b64.length + 3) % 4);
    const bin = atob(pad);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out.buffer;
  }

  function toB64u(buf) {
    const bytes = new Uint8Array(buf);
    let bin = '';
    for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }

  function errorName(e) {
    // NotAllowedError: the player cancelled or the prompt timed out.
    return (e && e.name) || 'Error';
  }

  window.foldingTablePasskeys = {
    supported: function () {
      return !!(window.PublicKeyCredential && navigator.credentials && window.isSecureContext);
    },

    create: async function (json) {
      const o = JSON.parse(json);
      o.challenge = toBytes(o.challenge);
      o.user.id = toBytes(o.user.id);
      o.excludeCredentials = (o.excludeCredentials || []).map(function (c) {
        return { type: c.type, id: toBytes(c.id) };
      });
      try {
        const cred = await navigator.credentials.create({ publicKey: o });
        return JSON.stringify({
          id: cred.id,
          rawId: toB64u(cred.rawId),
          type: cred.type,
          response: {
            clientDataJSON: toB64u(cred.response.clientDataJSON),
            attestationObject: toB64u(cred.response.attestationObject),
          },
        });
      } catch (e) {
        return JSON.stringify({ error: errorName(e) });
      }
    },

    get: async function (json) {
      const o = JSON.parse(json);
      o.challenge = toBytes(o.challenge);
      o.allowCredentials = (o.allowCredentials || []).map(function (c) {
        return { type: c.type, id: toBytes(c.id) };
      });
      try {
        const cred = await navigator.credentials.get({ publicKey: o });
        return JSON.stringify({
          id: cred.id,
          rawId: toB64u(cred.rawId),
          type: cred.type,
          response: {
            clientDataJSON: toB64u(cred.response.clientDataJSON),
            authenticatorData: toB64u(cred.response.authenticatorData),
            signature: toB64u(cred.response.signature),
            userHandle: cred.response.userHandle ? toB64u(cred.response.userHandle) : null,
          },
        });
      } catch (e) {
        return JSON.stringify({ error: errorName(e) });
      }
    },

    // Saves the player's data export as a file.
    download: function (name, text) {
      const a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
      a.download = name;
      document.body.appendChild(a);
      a.click();
      setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
    },

    // A short, coarse name for this device, such as "Firefox on Windows", so
    // a player can tell their signed-in devices apart. Not sent anywhere
    // except as the label of this device.
    label: function () {
      const ua = navigator.userAgent;
      const browser = /Edg\//.test(ua) ? 'Edge' : /Firefox\//.test(ua) ? 'Firefox'
        : /Chrome\//.test(ua) ? 'Chrome' : /Safari\//.test(ua) ? 'Safari' : 'Browser';
      const os = /iPhone|iPad/.test(ua) ? 'iOS' : /Android/.test(ua) ? 'Android'
        : /Mac OS X/.test(ua) ? 'macOS' : /Windows/.test(ua) ? 'Windows'
        : /CrOS/.test(ua) ? 'ChromeOS' : /Linux/.test(ua) ? 'Linux' : '';
      return os ? browser + ' on ' + os : browser;
    },
  };
})();
