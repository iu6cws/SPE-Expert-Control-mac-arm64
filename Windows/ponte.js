window.webkit = { messageHandlers: { spe: { postMessage: function (m) { window.speComando(JSON.stringify(m)); } } } };
