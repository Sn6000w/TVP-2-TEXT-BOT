const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('electronAPI', {
  isElectron: true,
  getDesktopSources: () => ipcRenderer.invoke('get-desktop-sources'),
  setSelectedSource: (id) => ipcRenderer.invoke('set-selected-source', id),
  saveVideoMp4: (filename, binaryData, isNativeMp4H264, trimStartSec) =>
    ipcRenderer.invoke('save-video-mp4', { filename, binaryData, isNativeMp4H264, trimStartSec }),
  saveImagePng: (filename, base64Data) =>
    ipcRenderer.invoke('save-image-png', { filename, base64Data }),
  openOutputFolder: () => ipcRenderer.invoke('open-output-folder'),
  openUpdateFolder: () => ipcRenderer.invoke('open-update-folder'),
  checkUpdatesNow: () => ipcRenderer.invoke('check-updates-now'),
  saveSecureKey: (keyText) => ipcRenderer.invoke('save-secure-key', keyText),
  loadSecureKey: () => ipcRenderer.invoke('load-secure-key'),
  getGithubRepo: () => ipcRenderer.invoke('get-github-repo'),
  setGithubRepo: (repoSlug) => ipcRenderer.invoke('set-github-repo', repoSlug),
  checkGithubUpdate: (repoOverride) => ipcRenderer.invoke('check-github-update', repoOverride),
  installGithubUpdate: (repoOverride) => ipcRenderer.invoke('install-github-update', repoOverride)
});
