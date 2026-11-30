import { initI18n, t, pieceName, factionName, onLocaleChange, setLanguage, setGender, getLanguage, getGender, refreshStaticTranslations } from './i18n/index.js';
import { GAME_CONFIG } from './config/gameConfig.js';
import { welcomeTextFor } from './content/mission.js?v=20261111-level-welcome-merged-1';
import { FACTIONS, PLAYER_FACTION_IDS } from './content/factions.js?v=20261111-green-characters-1';
import { getLevel, getNextLevel, listMechanicLabs, playerPresetBandForLevel } from './content/levels/index.js?v=20261130-ai-position-1';
import { GameState } from './core/GameState.js?v=20261130-ai-position-1';
import { AssetRegistry } from './systems/AssetRegistry.js';
import { AudioManager } from './systems/AudioManager.js?v=20260814-1700';
import { GameSessionStore, restoreSessionState } from './systems/GameSessionStore.js?v=20261111-rival-factions-1';
import { ProgressionStore } from './systems/ProgressionStore.js?v=20260821-evolution-3';
import { TutorialSystem } from './systems/TutorialSystem.js?v=20261125-promotion-close-1';
import { loadTutorialPreference, saveTutorialPreference } from './systems/TutorialPreference.js';
import { BoardRenderer } from './render/BoardRenderer.js?v=20261130-qa002-1';
import { turnStatusFor } from './render/turnStatus.js';
import { AIController, emergencyAiAction } from './ai/AIController.js?v=20261130-qa002-1';
import { aiRequestFor } from './ai/AIWorker.js?v=20261130-qa002-1';
import { legalActionsFor } from './core/rules.js?v=20261130-qa002-1';
import { victoryResultFor } from './core/victory.js';
import { survivalProgressFor, countSkippedSurvivalTurn } from './core/survival.js';
import { applyEncroachment } from './core/encroachment.js?v=20261130-qa002-1';
import { buildNextPlayerBand } from './core/campaign.js?v=20260821-budget-1';
import { deployEnemyWave } from './ai/DeploymentAI.js?v=20261118-deployment-points-1';

import { browserMatchLog } from './systems/MatchLog.js?v=20261130-match-logs-1';

export class GameApp {
  constructor() {
    this.board = document.querySelector('#board');
    this.gameShell = document.querySelector('#game-shell');
    this.homeScreen = document.querySelector('#home-screen');
    this.resultDialog = document.querySelector('#result-dialog');
    this.resultContent = document.querySelector('#result-content');
    this.welcomeDialog = document.querySelector('#welcome-dialog');
    this.welcomeTitle = document.querySelector('#welcome-title');
    this.welcomeMessage = document.querySelector('#welcome-message');
    this.welcomeStart = document.querySelector('#welcome-start');
    this.settingsDialog = document.querySelector('#settings-dialog');
    this.factionDialog = document.querySelector('#faction-dialog');
    this.tutorialCheckbox = document.querySelector('#faction-tutorials');
    this.tutorialsEnabled = loadTutorialPreference();
    this.notebook = document.querySelector('#notebook-ui');
    this.deploymentPanel = document.querySelector('#deployment-panel');
    this.deploymentPieces = document.querySelector('#deployment-pieces');
    this.deploymentStatus = document.querySelector('#deployment-status');
    this.enemyDeploymentPieces = document.querySelector('#enemy-deployment-pieces');
    this.deploymentRoundLabel = document.querySelector('#deployment-round-label');
    this.turnIndicator = document.querySelector('#turn-indicator');
    this.survivalCounter = document.querySelector('#survival-counter');
    this.survivalRemaining = document.querySelector('#survival-rounds-remaining');
    this.survivalTotal = document.querySelector('#survival-rounds-total');
    this.deploymentStart = document.querySelector('#deployment-start');
    this.assets = new AssetRegistry(FACTIONS);
    this.audio = new AudioManager();
    this.progression = new ProgressionStore(GAME_CONFIG.progressionStorageKey, GAME_CONFIG.defaultLevelId);
    this.session = new GameSessionStore(
      GAME_CONFIG.sessionStorageKey ?? 'bandas-del-tablero:session:v1',
      GAME_CONFIG.sessionSchemaVersion ?? 1,
      PLAYER_FACTION_IDS
    );
    this.tutorial = new TutorialSystem({ storagePrefix: GAME_CONFIG.tutorialStoragePrefix });
    this.level = null;
    this.state = null;
    this.renderer = null;
    this.ai = null;
    this.aiTimer = null;
    this.aiWorker = null;
    this.aiRequest = null;
    this.isTestMode = false;
    this.nextPlayerBand = null;
    this.lastDialog = null;
    this.matchLog = browserMatchLog();
  }

  logEvent(type, details = {}, snapshot = true) {
    this.matchLog.record(type, details, snapshot ? this.state : null);
  }

  logMobility() {
    const turn = this.state.currentTurn;
    try {
      const counts = {};
      for (const team of ['player','enemy']) {
        this.state.currentTurn = team;
        counts[team] = legalActionsFor(this.state, this.level).length;
      }
      return counts;
    } catch { return null; }
    finally { this.state.currentTurn = turn; }
  }

  beginMatchLog(reason) {
    this.matchLog.begin(this.level, this.state, {mode: this.isTestMode ? 'lab' : 'campaign', reason});
  }

  exportMatchLogs() {
    try { this.matchLog.download(document); }
    catch (error) { console.error('Match log export failed', error); }
  }

  appendLogExport(card) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'primary-button';
    button.textContent = t('ui.logs.export');
    button.addEventListener('click', () => this.exportMatchLogs());
    card.append(button);
  }

  async start() {
    const params = new URLSearchParams(location.search);
    const requestedLevelId = params.get(GAME_CONFIG.levelQueryParam);
    const requestedFactionId = params.get(GAME_CONFIG.factionQueryParam);
    const forceTutorial = params.get(GAME_CONFIG.tutorialQueryParam) === '1';
    try { await initI18n(); } catch (error) { console.error('Localizations could not be loaded', error); }
    this.bindMenu();
    window.addEventListener('error', event => this.logEvent('runtime.error', {message: String(event.message ?? 'Resource error').slice(0,500)}));
    window.addEventListener('unhandledrejection', event => this.logEvent('runtime.rejection', {message: String(event.reason?.message ?? event.reason).slice(0,500)}));
    onLocaleChange(() => this.refreshLanguage());
    window.addEventListener('game:return-home', () => this.showHome());
    if (requestedLevelId) {
      const playerFactionId = PLAYER_FACTION_IDS.includes(requestedFactionId) ? requestedFactionId : 'green';
      this.isTestMode = params.get('lab') === '1' &&
        listMechanicLabs().some(lab => lab.id === requestedLevelId);
      const requestedOptions = {
        playerFactionId,
        playerBand: this.isTestMode
          ? playerPresetBandForLevel(requestedLevelId, playerFactionId)
          : this.progression.getPlayerBand()
      };
      this.startGame(getLevel(requestedLevelId, requestedOptions) ?? getLevel(GAME_CONFIG.defaultLevelId), { forceTutorial });
    }
    else this.showHome();

    document.addEventListener('keydown', event => {
      if (this.state && !this.welcomeDialog?.open && (event.key === 'r' || event.key === 'R') && !this.state.pendingCapture) this.resetLevel();
    });

    document.addEventListener('pointerdown', () => this.audio.unlock(), { passive: true });
    window.addEventListener('resize', () => this.tutorial.reposition(), { passive: true });
    window.visualViewport?.addEventListener('resize', () => this.tutorial.reposition(), { passive: true });
  }

  bindMenu() {
    document.querySelector('#new-game').addEventListener('click', () => this.openFactionSelection());
    document.querySelector('#continue-game').addEventListener('click', () => this.continueGame());
    document.querySelector('#home-settings').addEventListener('click', () => this.openSettings());
    document.querySelector('#game-settings').addEventListener('click', () => this.openSettings());
    document.querySelector('#export-match-logs')?.addEventListener('click', () => this.exportMatchLogs());
    window.addEventListener('game:export-match-logs', () => this.exportMatchLogs());
    document.querySelector('#close-settings').addEventListener('click', () => this.settingsDialog.close());
    document.querySelector('#settings-language')?.addEventListener('change', event => setLanguage(event.target.value));
    document.querySelector('#settings-gender')?.addEventListener('change', event => setGender(event.target.value));
    document.querySelector('#faction-gender')?.addEventListener('change', event => setGender(event.target.value));
    this.tutorialCheckbox?.addEventListener('change', event => {
      this.setTutorialPreference(event.target.checked);
    });
    document.querySelector('#settings-tutorials')?.addEventListener('change', event => {
      this.setTutorialPreference(event.target.checked);
    });
    window.addEventListener('game:tutorial-preference', event => {
      this.setTutorialPreference(event.detail.enabled);
    });
    this.syncTutorialSettings();
    document.querySelector('#close-faction-selection').addEventListener('click', () => this.factionDialog.close());
    this.deploymentStart?.addEventListener('click', () => this.startDeployedGame());
    this.welcomeStart?.addEventListener('click', () => this.welcomeDialog?.close());
    document.querySelector('#welcome-close')?.addEventListener('click', () => this.welcomeDialog?.close());
    document.querySelectorAll('[data-player-faction]').forEach(button => {
      button.addEventListener('click', () => this.startNewGame(button.dataset.playerFaction));
    });
  }

  refreshLanguage() {
    refreshStaticTranslations();
    if (this.welcomeDialog?.open) this.showWelcome();
    if (this.renderer && this.state) this.render();
    if (this.resultDialog?.open && this.lastDialog) {
      const dialog = this.lastDialog;
      if (dialog.type === 'skip') this.showTurnPassed(dialog.team);
      if (dialog.type === 'draw') this.showDrawDialog();
      if (dialog.type === 'result') this.showResult(dialog.winner, dialog.playerRecruits, dialog.enemyRecruits);
    }
  }

  openFactionSelection() {
    if (this.tutorialCheckbox) this.tutorialCheckbox.checked = this.tutorialsEnabled;
    if (!this.factionDialog.open) this.factionDialog.showModal();
  }

  startNewGame(playerFactionId) {
    if (!PLAYER_FACTION_IDS.includes(playerFactionId)) return;
    if (this.tutorialCheckbox) this.setTutorialPreference(this.tutorialCheckbox.checked);
    this.isTestMode = false;
    this.session.clear();
    if (this.factionDialog.open) this.factionDialog.close();
    this.startGame(getLevel(GAME_CONFIG.defaultLevelId, { playerFactionId }));
  }

  showHome() {
    if (this.state && !this.gameShell.hidden) this.logEvent('match.left');
    this.isTestMode = false;
    this.cancelAiTurn();
    if (this.welcomeDialog?.open) this.welcomeDialog.close();
    this.renderer?.clearVisualEffects();
    this.tutorial.clearTooltip();
    if (this.factionDialog.open) this.factionDialog.close();
    this.gameShell.hidden = true;
    this.homeScreen.hidden = false;
    document.querySelector('#continue-game').disabled = !this.session.load();
  }

  startGame(level, options = {}) {
    this.homeScreen.hidden = true;
    this.gameShell.hidden = false;
    this.loadLevel(level, options);
  }

  continueGame() {
    this.isTestMode = false;
    const saved = this.session.load();
    const level = saved && getLevel(saved.levelId, {
      playerFactionId: saved.playerFactionId,
      playerBand: this.progression.getPlayerBand()
    });
    if (!level) { this.session.clear(); this.showHome(); return; }
    this.startGame(level, { savedState: saved.state });
  }

  syncTutorialSettings() {
    window.turnOverTutorialsEnabled = this.tutorialsEnabled;
    for (const id of ['faction-tutorials', 'settings-tutorials', 'notebook-tutorials']) {
      const checkbox = document.getElementById(id);
      if (checkbox) checkbox.checked = this.tutorialsEnabled;
    }
  }

  setTutorialPreference(enabled) {
    this.tutorialsEnabled = saveTutorialPreference(enabled);
    this.syncTutorialSettings();
    this.tutorial.setEnabled(this.tutorialsEnabled);
    if (this.tutorialsEnabled && this.state && this.renderer && !this.gameShell.hidden) this.render();
  }

  openSettings() {
    this.syncTutorialSettings();
    if (!this.settingsDialog.open) this.settingsDialog.showModal();
  }
  loadLevel(level, { forceTutorial = false, savedState = null } = {}) {
    if (!level) throw new Error(t('ui.game.no_level'));
    this.cancelAiTurn();
    this.tutorial.clearTooltip();
    if (this.welcomeDialog?.open) this.welcomeDialog.close();
    this.nextPlayerBand = null;
    this.level = level;
    window.turnOverNotebookLevel = { id: level.id, rules: level.rules, hasMissionKing: level.units.some(unit => unit.missionKing), playerFactionId: level.teams.player, playtest: this.isTestMode };
    window.dispatchEvent(new Event('game:mission-updated'));
    this.state = new GameState(level);
    if (savedState) this.restoreSavedState(savedState);
    this.beginMatchLog(savedState ? 'resumed' : 'new');
    this.ai = level.ai ? new AIController(level.ai) : null;
    this.renderer = new BoardRenderer({
      board: this.board,
      level,
      state: this.state,
      assets: this.assets,
      onCellClick: (option, unit, x, y) => this.cellClick(option, unit, x, y),
      onCaptureAction: action => this.resolveCapture(action)
    });
    this.audio.configure(level.music);
    this.tutorial.configure(level.id, level.tutorial, { forceEnabled: forceTutorial || this.tutorialsEnabled, preferenceEnabled: this.tutorialsEnabled });
    if (this.resultDialog.open) this.resultDialog.close();
    this.resolvePhase();
    this.saveSession();
    if (!savedState) this.showWelcome();
  }

  showWelcome() {
    const message = welcomeTextFor(this.level, t);
    if (!message || !this.welcomeDialog) return;
    this.welcomeTitle.textContent = this.level.nameKey ? t(this.level.nameKey) : this.level.name;
    this.welcomeMessage.textContent = message;
    this.welcomeStart.textContent = t('ui.welcome.start');
    if (!this.welcomeDialog.open) this.welcomeDialog.showModal();
  }

  restoreSavedState(savedState) {
    restoreSessionState(this.state, savedState);
  }

  saveSession() {
    if (!this.isTestMode && this.level && this.state && !this.state.finished) this.session.save(this.level, this.state);
  }

  resetLevel(reason = 'manual') {
    this.logEvent('match.reset', {reason});
    this.cancelAiTurn();
    this.renderer?.clearVisualEffects();
    this.state.reset();
    this.beginMatchLog('reset:' + reason);
    this.saveSession();
    if (this.resultDialog.open) this.resultDialog.close();
    this.resolvePhase();
    this.showWelcome();
  }

  resolvePhase() {
    if (this.state.isDeploying()) {
      if (this.state.isAlternatingDeployment() && this.state.deploymentTurn === 'enemy') this.deployEnemy();
      this.render();
      return;
    }
    this.resolveTurn();
  }

  render() {
    this.tutorial.setPhase(this.state.isDeploying() ? 'deployment' : 'play');
    this.renderTurnIndicator();
    this.renderSurvivalCounter();
    window.turnOverNotebookState = { units: this.state.units, assets: this.assets, level: this.level };
    window.dispatchEvent(new Event('game:rosters-updated'));
    this.renderer.render();
    this.renderDeployment();
    if (this.state.pendingClosure) this.tutorial.notify('trap-warning');
    this.tutorial.render(this.board, anchor => {
      if (anchor?.type === 'notebook') return this.deploymentPieces?.getBoundingClientRect();
      if (anchor?.type === 'deployment-board' || anchor?.type === 'board') return this.board.getBoundingClientRect();
      return null;
    }, { notebook: this.notebook, onSkipTutorials: () => this.setTutorialPreference(false) });
  }

  renderTurnIndicator() {
    if (!this.turnIndicator) return;
    const status = turnStatusFor(this.state, Boolean(this.aiRequest?.searching));
    this.turnIndicator.hidden = !status;
    if (!status) return;
    this.turnIndicator.dataset.status = status.kind;
    const label = t(status.key);
    if (this.turnIndicator.textContent !== label) this.turnIndicator.textContent = label;
  }

  renderSurvivalCounter() {
    if (!this.survivalCounter) return;
    const progress = survivalProgressFor(this.state, this.level);
    const visible = Boolean(progress && !this.state.isDeploying());
    this.survivalCounter.hidden = !visible;
    if (!visible) return;
    if (this.survivalRemaining) this.survivalRemaining.textContent = String(progress.remaining);
    if (this.survivalTotal) this.survivalTotal.textContent = '/ ' + progress.total;
  }

  renderDeployment() {
    const deploying = Boolean(this.state?.isDeploying());
    if (this.deploymentPanel) this.deploymentPanel.hidden = !deploying;
    this.notebook?.classList.toggle('is-deploying', deploying);
    if (!deploying || !this.deploymentPieces) return;

    const alternating = this.state.isAlternatingDeployment();
    const roster = this.state.deploymentRoster();
    const units = this.state.deploymentUnits();
    const playerTurn = !alternating || this.state.deploymentTurn === 'player';
    if (this.deploymentRoundLabel) this.deploymentRoundLabel.textContent = alternating
      ? t('ui.deployment.round_label', { round: this.state.deploymentRound, action: t(playerTurn ? 'ui.deployment.your_turn' : 'ui.deployment.enemy_turn') })
      : t('ui.deployment.title');
    if (this.enemyDeploymentPieces) {
      const enemies = this.state.deploymentRoster('enemy');
      this.fitRosterGrid(this.enemyDeploymentPieces, enemies.length);
      this.enemyDeploymentPieces.replaceChildren();
      for (const enemy of enemies) {
        const card = document.createElement('div');
        card.className = 'deployment-piece-card';
        const tile = document.createElement('div');
        tile.className = `deployment-piece readonly ${enemy.inReserve ? 'in-reserve' : 'in-lineup'}`;
        tile.setAttribute('role', 'img');
        tile.setAttribute('aria-label', t('ui.deployment.enemy_piece_aria', { name: pieceName(enemy), status: t(enemy.inReserve ? 'ui.deployment.status_pending_lower' : 'ui.deployment.status_board_lower') }));
        tile.title = pieceName(enemy);
        this.applyDeploymentPalette(tile, enemy);
        const fallback = document.createElement('span');
        fallback.className = 'deployment-piece-fallback';
        fallback.textContent = enemy.fallbackGlyph;
        tile.append(fallback);
        const asset = this.assets.pieceAsset(enemy);
        if (asset) {
          const image = document.createElement('img');
          image.className = 'deployment-piece-image';
          image.src = this.assets.resolve(asset);
          image.alt = '';
          image.draggable = false;
          image.addEventListener('error', () => {
            image.remove();
            tile.classList.remove('has-image');
          }, { once: true });
          tile.append(image);
          tile.classList.add('has-image');
        }
        const cost = document.createElement('span');
        cost.className = 'deployment-piece-cost';
        cost.textContent = t('ui.deployment.points', { count: this.state.deploymentUnitCost(enemy) });
        tile.append(cost);
        if (enemy.evolutionStage === 'evolved') {
          const evolved = document.createElement('span');
          evolved.className = 'deployment-piece-evolved';
          evolved.textContent = '+';
          tile.append(evolved);
        }
        const name = document.createElement('span');
        name.className = 'deployment-piece-name';
        name.textContent = pieceName(enemy);
        const status = document.createElement('span');
        status.className = 'deployment-piece-meta';
        status.textContent = t(enemy.inReserve ? 'ui.deployment.status_pending' : 'ui.deployment.status_board');
        card.append(tile, name, status);
        this.enemyDeploymentPieces.append(card);
      }
    }
    const pointLimit = this.state.deploymentPointLimit();
    const budgeted = pointLimit != null;
    this.fitRosterGrid(this.deploymentPieces, roster.length);
    this.deploymentPieces.replaceChildren();

    for (const unit of roster) {
      const card = document.createElement('div');
      card.className = 'deployment-piece-card';

      const button = document.createElement('button');
      button.type = 'button';
      button.className = `deployment-piece ${unit.id === this.state.selectedId ? 'selected' : ''} ${unit.inReserve ? 'in-reserve' : 'in-lineup'}${unit.missionKing ? ' mission-king' : ''}`;
      const cost = this.state.deploymentUnitCost(unit);
      const affordable = this.state.canAffordDeploymentUnit(unit);
      const insufficientPoints = unit.inReserve && !affordable;
      const statusKey = insufficientPoints ? 'ui.deployment.status_insufficient_points' :
        unit.inReserve ? 'ui.deployment.status_pending' : 'ui.deployment.status_board';
      const locked = unit.missionKing || (alternating && (this.state.isDeploymentCommitted(unit) || !playerTurn));
      button.disabled = Boolean(locked || insufficientPoints);
      button.setAttribute('aria-pressed', String(!unit.inReserve));
      button.setAttribute('aria-label', unit.missionKing ? t('ui.mission.king_aria') : t('ui.deployment.unit_aria', { action: t(unit.inReserve ? 'ui.deployment.select' : 'ui.deployment.reposition'), name: pieceName(unit), points: cost, status: t(statusKey + '_lower'), evolved: unit.evolutionStage === 'evolved' ? t('ui.board.evolved') : '' }));
      this.applyDeploymentPalette(button, unit);

      const fallback = document.createElement('span');
      fallback.className = 'deployment-piece-fallback';
      fallback.textContent = unit.fallbackGlyph;
      button.append(fallback);

      const asset = this.assets.pieceAsset(unit);
      if (asset) {
        const image = document.createElement('img');
        image.className = 'deployment-piece-image';
        image.src = this.assets.resolve(asset);
        image.alt = '';
        image.draggable = false;
        image.addEventListener('error', () => {
          image.remove();
          button.classList.remove('has-image');
        }, { once: true });
        button.append(image);
        button.classList.add('has-image');
      }

      const costBadge = document.createElement('span');
      costBadge.className = 'deployment-piece-cost';
      costBadge.textContent = unit.missionKing ? t('ui.mission.king_tag') : t('ui.deployment.points', { count: cost });
      button.append(costBadge);

      if (unit.evolutionStage === 'evolved') {
        const evolved = document.createElement('span');
        evolved.className = 'deployment-piece-evolved';
        evolved.textContent = '+';
        evolved.setAttribute('aria-hidden', 'true');
        button.append(evolved);
      }

      const name = document.createElement('span');
      name.className = 'deployment-piece-name';
      name.textContent = pieceName(unit);

      button.addEventListener('click', () => {
        if (!playerTurn || unit.missionKing || (alternating && this.state.isDeploymentCommitted(unit))) return;
        if (this.state.selectedId === unit.id) this.state.clearSelection();
        else {
          this.state.setSelected(unit.id);
          if (unit.inReserve) this.tutorial.notify('deployment-unit-selected');
        }
        this.render();
      });
      const status = document.createElement('div');
      status.className = 'deployment-piece-meta';
      const statusLabel = document.createElement('span');
      if (insufficientPoints) status.classList.add('insufficient-points');
      statusLabel.textContent = unit.missionKing ? t('ui.mission.king_status') : t(statusKey);
      status.append(statusLabel);

      if (budgeted && !unit.missionKing && !unit.inReserve && (!alternating || (playerTurn && !this.state.isDeploymentCommitted(unit)))) {
        const remove = document.createElement('button');
        remove.type = 'button';
        remove.className = 'deployment-piece-remove';
        remove.textContent = '×';
        remove.title = t('ui.deployment.remove_title', { name: pieceName(unit) });
        remove.setAttribute('aria-label', t('ui.deployment.remove_aria', { name: pieceName(unit) }));
        remove.addEventListener('click', () => {
          if (!this.state.reserveDeploymentUnit(unit)) return;
          this.logEvent('deployment.reserve', {unitId:unit.id});
          this.saveSession();
          this.render();
        });
        status.append(remove);
      }
      card.append(button, name, status);

      this.deploymentPieces.append(card);
    }

    const selected = this.state.selected();
    const spent = this.state.deploymentPointsSpent();
    const placed = units.filter(unit => unit.x != null && unit.y != null).length;
    const complete = this.state.deploymentComplete() && !selected?.inReserve;
    const budgetText = budgeted ? `${spent}/${pointLimit} pts` : `${placed}/${units.length}`;

    if (this.deploymentStatus) {
      if (selected?.inReserve) {
        const cost = this.state.deploymentUnitCost(selected);
        const afterPlacement = budgeted ? t('ui.deployment.place_remaining', { points: pointLimit - spent - cost }) : '';
        this.deploymentStatus.textContent = t('ui.deployment.place', { name: pieceName(selected), cost, remaining: afterPlacement, budget: budgetText });
      } else if (complete) {
        this.deploymentStatus.textContent = t('ui.deployment.ready', { count: units.length, budget: budgetText });
      } else if (selected) {
        this.deploymentStatus.textContent = t('ui.deployment.move', { name: pieceName(selected), budget: budgetText });
      } else if (budgeted) {
        this.deploymentStatus.textContent = t('ui.deployment.pick', { budget: budgetText, points: pointLimit - spent });
      } else {
        this.deploymentStatus.textContent = t('ui.deployment.choose', { placed, total: units.length });
      }
    }
    if (alternating && this.deploymentStatus) {
      const used = this.state.deploymentRoundPlaced('player');
      const quota = this.state.deploymentRoundQuota('player');
      this.deploymentStatus.textContent = t('ui.deployment.round_progress', { round: this.state.deploymentRound, used, quota, budget: budgetText });
    }
    if (this.deploymentStart) {
      const available = alternating ? this.state.canFinishDeploymentRound() && !selected?.inReserve : complete;
      this.deploymentStart.hidden = !available;
      this.deploymentStart.textContent = t(alternating && this.state.deploymentRound < 3 ? 'ui.deployment.confirm_round' : 'ui.deployment.start');
    }
  }

  fitRosterGrid(grid, count) {
    const cols = Math.min(4, Math.max(1, count));
    const rows = Math.max(1, Math.ceil(count / cols));
    grid.style.setProperty('--roster-cols', String(cols));
    grid.style.setProperty('--roster-rows', String(rows));
    // Fixed design-space pixels: never depend on row percentages or container queries.
    // Both bands and the combat notebook use the same piece-width calculation.
    grid.style.setProperty('--roster-tile-width', `${Math.max(20, Math.min(48, Math.floor(60 / rows)))}px`);
  }

  applyDeploymentPalette(element, unit) {
    const palette = this.assets.piecePalette(unit);
    if (!palette) return;
    element.style.setProperty('--unit-primary', palette.primary);
    element.style.setProperty('--unit-secondary', palette.secondary);
    element.style.setProperty('--unit-text', palette.text);
  }

  cellClick(option, unit, x, y) {
    if (this.state.finished || this.state.pendingCapture) return;
    if (this.state.isDeploying()) {
      this.deploymentCellClick(unit, x, y);
      return;
    }
    if (this.ai?.isTurn(this.state)) return;
    if (option) {
      this.perform(this.state.selected(), option);
      return;
    }

    if (unit?.team === this.state.currentTurn) {
      this.state.setSelected(unit.id);
      this.tutorial.notify('unit-selected');
    } else {
      this.state.clearSelection();
    }
    this.render();
  }

  deploymentCellClick(unit, x, y) {
    if (this.state.isAlternatingDeployment() && this.state.deploymentTurn !== 'player') return;
    const deploymentTeam = this.state.deploymentTeam();
    if (unit?.team === deploymentTeam) {
      if (this.state.isAlternatingDeployment() && this.state.isDeploymentCommitted(unit)) return;
      this.state.setSelected(unit.id);
      this.render();
      return;
    }

    const selected = this.state.selected();
    const from = selected?.x == null ? null : { x: selected.x, y: selected.y };
    if (!selected || !this.state.placeDeploymentUnit(selected, x, y)) return;
    if (from) this.renderer.queueMovement(selected, from);
    else this.renderer.queueDeployment(selected);
    this.state.clearSelection();
    this.tutorial.notify('deployment-unit-placed');
    this.logEvent('deployment.place', {unitId:selected.id, from, to:{x,y}});
    this.saveSession();
    this.render();
  }

  deployEnemy() {
    if (!this.state?.isAlternatingDeployment() || this.state.deploymentTurn !== 'enemy') return;
    const previous = new Map(this.state.units.filter(unit => unit.team === 'enemy').map(unit => [unit.id, { x: unit.x, y: unit.y }]));
    deployEnemyWave(this.state, this.level);
    for (const unit of this.state.units.filter(unit => unit.team === 'enemy' && unit.x != null && unit.y != null)) {
      const from = previous.get(unit.id);
      if (!from || from.x == null || from.y == null) this.renderer.queueDeployment(unit);
      else this.renderer.queueMovement(unit, from);
    }
    this.state.finishEnemyDeploymentRound();
    this.logEvent('deployment.enemy-wave');
    this.saveSession();
  }

  startDeployedGame() {
    if (this.state?.isAlternatingDeployment() && this.state.deploymentRound < 3) {
      if (!this.state.canFinishDeploymentRound() || !this.state.advanceDeploymentRound()) return;
      this.logEvent('deployment.confirm');
      this.deployEnemy();
      this.tutorial.notify('deployment-round-confirmed');
      this.saveSession();
      this.render();
      return;
    }
    if (!this.state?.beginPlay()) return;
    this.logEvent('combat.started');
    this.saveSession();
    this.resolveTurn();
  }

  perform(unit, option) {
    if (!unit || this.state.finished || this.state.pendingCapture) return;
    if (option.kind === 'royal-swap') {
      const partner = this.state.units.find(piece => piece.id === option.targetId);
      if (partner && this.state.swapRoyalPair(unit, partner)) {
        this.tutorial.notify('move-completed');
        this.finishMove({kind:'royal-swap',unitId:unit.id,targetId:partner.id});
      }
      return;
    }
    if (option.kind === 'capture') {
      this.chooseCaptureAction(unit, option);
      return;
    }
    this.moveUnit(unit, option);
  }

  moveUnit(unit, option) {
    const from = { x: unit.x, y: unit.y };
    this.state.leaveOrigin(unit);
    this.state.completeMove(unit, option);
    this.renderer.queueMovement(unit, from);
    this.tutorial.notify('move-completed');
    this.finishMove({kind:option.kind,unitId:unit.id,from,to:{x:option.x,y:option.y}});
  }

  chooseCaptureAction(unit, option) {
    const target = this.state.activeAt(option.x, option.y);
    if (!target || target.team === unit.team) return;
    this.state.pendingCapture = { unitId: unit.id, targetId: target.id, x: option.x, y: option.y };
    this.render();
  }

  resolveCapture(action) {
    const pending = this.state.pendingCapture;
    if (!pending || this.state.finished) return;

    const unit = this.state.units.find(piece => piece.id === pending.unitId);
    const target = this.state.units.find(piece => piece.id === pending.targetId);
    this.state.pendingCapture = null;

    if (!unit || !target || !this.state.active(unit) || !this.state.active(target)) {
      this.render();
      return;
    }

    const intent = {kind:action,unitId:unit.id,targetId:target.id,from:{x:unit.x,y:unit.y},to:{x:pending.x,y:pending.y}};
    if (this.state.rejectAttack(unit, target)) {
      this.tutorial.notify('capture-rejected');
      this.finishMove({...intent,rejected:true});
      return;
    }

    const from = { x: unit.x, y: unit.y };
    this.state.leaveOrigin(unit);

    if (action === 'capture') {
      target.captured = true;
      target.capturedBy = unit.team;
      target.x = pending.x;
      target.y = pending.y;
    } else {
      target.destroyed = true;
      target.captured = false;
      target.capturedBy = null;
      target.x = null;
      target.y = null;
    }

    this.state.completeMove(unit, { ...pending, kind: action });
    this.renderer.queueMovement(unit, from);
    this.renderer.queueImpact(action, pending.x, pending.y);
    this.tutorial.notify('capture-resolved');
    this.finishMove(intent);
  }

  finishMove(action = {}) {
    this.state.clearSelection();
    this.state.combatActionsCompleted += 1;
    this.logEvent('combat.action', action);
    this.checkEnd();
    if (this.state.finished) return;
    const closure = applyEncroachment(this.state, this.level);
    if (closure.status !== 'inactive') {
      const mobility = this.logMobility();
      this.logEvent('arena.closure', {...closure,mobility});
      if ((closure.status === 'trapped' || closure.noNextCandidate) && mobility && (!mobility.player || !mobility.enemy)) {
        this.logEvent('diagnostic.warning', {code:'arena-loss-with-immobile-band',mobility});
      }
    }
    this.checkEnd(); // A collapsing tile can destroy a king or the last unit.
    if (this.state.finished) return;
    if (closure.status === 'trapped' || closure.noNextCandidate) {
      this.finishEncroachmentLoss();
      return;
    }
    this.state.changeTurn();
    this.saveSession();
    this.resolveTurn();
  }

  resolveTurn() {
    this.cancelAiTurn();
    if (this.state.finished || this.state.isDeploying()) return;

    const legalCount = legalActionsFor(this.state, this.level).length;
    this.logEvent('turn.started', {legalCount});
    if (legalCount) {
      this.render();
      this.scheduleAiTurn();
      return;
    }

    // Check a terminal objective before skipping a turn; the skip does not count
    // as an action and must never create a new obstacle.
    this.checkEnd();
    if (this.state.finished) return;
    const skippedTeam = this.state.currentTurn;
    this.state.clearSelection();
    countSkippedSurvivalTurn(this.state, this.level, skippedTeam);
    this.state.changeTurn();
    this.logEvent('turn.skipped', {team:skippedTeam,reason:'no-legal-actions'});
    this.checkEnd();
    if (this.state.finished) return;
    const nextLegalCount = legalActionsFor(this.state, this.level).length;
    this.logEvent('turn.started', {legalCount:nextLegalCount});
    if (nextLegalCount) {
      this.render();
      this.showTurnPassed(skippedTeam);
      return;
    }

    this.finishDraw();
  }

  showTurnPassed(team) {
    this.lastDialog = { type: 'skip', team };
    this.resultContent.innerHTML = '';
    const card = document.createElement('section');
    card.className = 'modal-card end-card';
    const title = document.createElement('h2');
    title.textContent = t('ui.result.skip_title');
    const explanation = document.createElement('p');
    explanation.textContent = t('ui.result.skip_body', { faction: this.factionName(team) });

    const actions = document.createElement('div');
    actions.className = 'result-actions';
    const continueTurn = document.createElement('button');
    continueTurn.type = 'button';
    continueTurn.className = 'primary-button';
    continueTurn.textContent = t('ui.result.continue');
    continueTurn.addEventListener('click', () => {
      if (this.resultDialog.open) this.resultDialog.close();
      this.render();
      this.scheduleAiTurn();
    });
    actions.append(continueTurn);

    card.append(title, explanation, actions);
    this.appendLogExport(card);
    this.resultContent.append(card);
    if (!this.resultDialog.open) this.resultDialog.showModal();
  }

  scheduleAiTurn() {
    this.cancelAiTurn();
    if (!this.ai?.isTurn(this.state)) return;

    // Think during the animation/artificial delay instead of wasting it.
    this.requestAiAction(Math.max(this.ai.thinkDelayMs, this.renderer?.remainingAnimationMs() ?? 0));
  }

  cancelAiTurn() {
    if (this.aiTimer != null) window.clearTimeout(this.aiTimer);
    this.aiTimer = null;
    // Terminate an in-flight search on reset, level change or exit.
    if (this.aiRequest) {
      window.clearTimeout(this.aiRequest.watchdog);
      this.aiRequest = null;
      this.aiWorker?.terminate();
      this.aiWorker = null;
      this.renderTurnIndicator();
    }
  }

  requestAiAction(minDelayMs = 0) {
    if (!this.ai?.isTurn(this.state)) return;
    const request = { state: this.state, level: this.level, searching: true,
      earliestApply: performance.now() + minDelayMs };
    this.aiRequest = request;
    this.logEvent('ai.request', {budgetMs:this.ai.searchBudgetMs,depth:this.ai.depth}, false);
    this.renderTurnIndicator();

    const isCurrent = () => this.aiRequest === request &&
      this.state === request.state && this.level === request.level &&
      !this.gameShell.hidden && this.ai?.isTurn(this.state);

    const applyResult = (action, failed = false) => {
      if (!isCurrent() || !request.searching) return;
      window.clearTimeout(request.watchdog);
      request.searching = false;
      this.renderTurnIndicator();
      const apply = () => {
        if (!isCurrent()) return;
        this.aiTimer = null;
        this.aiRequest = null;
        this.playAiTurn(action, { progress: request.progress?.action, failed });
      };
      const remaining = request.earliestApply - performance.now();
      if (remaining > 0) this.aiTimer = window.setTimeout(apply, remaining);
      else apply();
    };

    const fail = error => {
      if (!isCurrent() || !request.searching) return;
      this.aiWorker?.terminate();
      this.aiWorker = null;
      this.renderTurnIndicator();
      console.error('AI worker failed', this.level.id, error, request.progress?.completedDepth ?? null);
      this.logEvent('ai.failure', {message:String(error?.message ?? error).slice(0,500),completedDepth:request.progress?.completedDepth ?? null});
      // Revalidate even the last progress result when applying to the live board.
      applyResult(null, true);
    };

    try {
      // A fresh worker isolates queued messages from previous requests.
      this.aiWorker?.terminate();
      this.aiWorker = null;
      this.aiWorker = new Worker(new URL('./ai/AIWorker.js?v=20261130-qa002-1', import.meta.url), { type: 'module' });
      this.aiWorker.onmessage = event => {
        if (!isCurrent() || !request.searching) return;
        if (!event.data || typeof event.data !== 'object' || Array.isArray(event.data)) {
          fail('Invalid AI worker message');
          return;
        }
        if (event.data.progress) {
          request.progress = event.data.progress;
          return;
        }
        if (event.data.error) {
          fail(event.data.error);
          return;
        }
        if (event.data.stats) console.debug('AI search', this.level.id, event.data.stats);
        this.logEvent('ai.result', {action:event.data.action,stats:event.data.stats ?? null}, false);
        applyResult(event.data.action);
      };
      this.aiWorker.onerror = event => fail(event.message);
      this.aiWorker.onmessageerror = event => fail(event);
      // Independent hard watchdog also covers worker startup or a stalled search.
      request.watchdog = window.setTimeout(() => fail('AI worker exceeded its deadline'),
        this.ai.searchBudgetMs + 1000);
      this.aiWorker.postMessage(aiRequestFor(this.state, this.level));
    } catch (error) {
      fail(error);
    }
  }

  playAiTurn(action, { progress = null, failed = false } = {}) {
    if (!this.ai?.isTurn(this.state) || this.state.isDeploying() || this.gameShell.hidden) return;
    // The worker is not authoritative. Match every action field against the
    // current board, including after a delay, and execute only the canonical move.
    const legal = legalActionsFor(this.state, this.level);
    const match = candidate => candidate && typeof candidate === 'object'
      ? legal.find(move => move.unitId === candidate.unitId && move.kind === candidate.kind &&
          move.x === candidate.x && move.y === candidate.y && move.targetId === candidate.targetId)
      : undefined;
    let selected = match(action);
    if (!selected && !failed) {
      this.logEvent(action == null ? 'ai.no-action' : 'ai.invalid-action',
        {action: action ?? null, reason: 'not-legal-in-current-state', legalCount: legal.length});
    }
    if (!legal.length) {
      // Only genuine immobility can cause a skip or draw. Do not retry a search
      // merely because the worker returned null while moves were available.
      this.resolveTurn();
      return;
    }
    if (!selected) {
      selected = match(progress);
      let source = 'progress';
      if (!selected) {
        source = 'emergency';
        try { selected = match(emergencyAiAction(this.state, this.level, this.ai)); }
        catch (error) {
          this.logEvent('diagnostic.warning', {code:'ai-emergency-failed',message:String(error)});
        }
      }
      if (!selected) {
        selected = legal[0];
        source = 'first-legal';
      }
      this.logEvent('ai.fallback', {action:selected,source}, false);
    }
    this.executeAiAction(selected);
  }

  // This method accepts only a canonical action already validated by playAiTurn.
  executeAiAction(action) {
    const unit = this.state.units.find(piece => piece.id === action.unitId);
    if (action.kind === 'royal-swap') {
      const partner = this.state.units.find(piece => piece.id === action.targetId);
      if (this.state.swapRoyalPair(unit, partner)) this.finishMove(action);
      else {
        this.logEvent('ai.invalid-action', {action,reason:'invalid-royal-swap'});
        // Both generators now share the swap capability checks. In case of an
        // unexpected executor mismatch, try at most one non-swap alternative.
        const alternative = legalActionsFor(this.state, this.level).find(move => move.kind !== 'royal-swap');
        if (alternative) {
          this.logEvent('ai.fallback', {action:alternative,source:'first-legal'}, false);
          this.executeAiAction(alternative);
        } else {
          // A rule/executor mismatch is an internal error, not a worker retry.
          // Surface it through the existing diagnostics instead of searching forever.
          this.logEvent('diagnostic.warning', {code:'ai-no-executable-action'});
          this.finishDraw();
        }
      }
      return;
    }

    if (action.kind === 'move') {
      this.moveUnit(unit, action);
      return;
    }

    const target = this.state.units.find(piece => piece.id === action.targetId);
    const intent = {...action,from:{x:unit.x,y:unit.y}};
    if (this.state.rejectAttack(unit, target)) {
      this.finishMove({...intent,rejected:true});
      return;
    }
    const from = { x: unit.x, y: unit.y };
    this.state.leaveOrigin(unit);

    if (action.kind === 'capture') {
      target.captured = true;
      target.destroyed = false;
      target.capturedBy = unit.team;
      target.x = action.x;
      target.y = action.y;
    } else {
      target.destroyed = true;
      target.captured = false;
      target.capturedBy = null;
      target.x = null;
      target.y = null;
    }

    this.state.completeMove(unit, action);
    this.renderer.queueMovement(unit, from);
    this.renderer.queueImpact(action.kind, action.x, action.y);
    this.finishMove(intent);
  }

  checkEnd() {
    const result = victoryResultFor(this.state, this.level);
    if (result) this.finish(result.winner, result.reason);
  }

  finishEncroachmentLoss() {
    if (this.state.finished) return;
    this.state.finished = true;
    this.logEvent('match.ended', {winner:'enemy',reason:'encroachment'});
    if (!this.isTestMode) this.session.clear();
    this.cancelAiTurn();
    this.render();
    this.lastDialog = null;
    this.resultContent.replaceChildren();
    const card = document.createElement('section');
    card.className = 'modal-card end-card';
    const heading = document.createElement('h2');
    heading.textContent = t('ui.encroachment.loss_title');
    const message = document.createElement('p');
    message.textContent = t('ui.encroachment.loss_body');
    card.append(heading, message);
    this.appendLogExport(card);
    this.resultContent.append(card);
    if (!this.resultDialog.open) this.resultDialog.showModal();
    const finishedState = this.state;
    window.setTimeout(() => {
      if (this.state === finishedState && this.homeScreen.hidden) this.resetLevel('encroachment');
    }, 2000);
  }

  finish(winner, reason = 'objective') {
    if (this.state.finished) return;
    this.state.finished = true;
    if (!this.isTestMode) this.session.clear();

    const playerRecruits = this.state.unresolvedPrisoners().filter(unit => unit.capturedBy === 'player');
    const enemyRecruits = this.state.unresolvedPrisoners().filter(unit => unit.capturedBy === 'enemy');
    playerRecruits.forEach(unit => { unit.recruitedBy = 'player'; });
    enemyRecruits.forEach(unit => { unit.recruitedBy = 'enemy'; });
    this.nextPlayerBand = winner === 'player' ? buildNextPlayerBand(this.state.units, this.level.id) : null;

    if (winner === 'player' && !this.isTestMode) {
      this.progression.completeLevel(this.level.id, {
        nextLevelId: this.level.nextLevelId,
        recruitedUnitIds: playerRecruits.map(unit => unit.id),
        playerBand: this.nextPlayerBand
      });
    }

    this.logEvent('match.ended', {winner,reason,playerRecruits:playerRecruits.map(u=>u.id),enemyRecruits:enemyRecruits.map(u=>u.id)});
    this.render();
    this.showResult(winner, playerRecruits, enemyRecruits);
  }

  finishDraw() {
    if (this.state.finished) return;
    this.state.finished = true;
    this.logEvent('match.ended', {winner:null,reason:'no-legal-actions'});
    if (!this.isTestMode) this.session.clear();
    this.cancelAiTurn();
    this.render();

    this.showDrawDialog();
  }

  showDrawDialog() {
    this.lastDialog = { type: 'draw' };
    this.resultContent.innerHTML = '';
    const card = document.createElement('section');
    card.className = 'modal-card end-card';
    const title = document.createElement('h2');
    title.textContent = t('ui.result.draw_title');
    const explanation = document.createElement('p');
    explanation.textContent = t('ui.result.draw_body');

    const actions = document.createElement('div');
    actions.className = 'result-actions';
    const restart = document.createElement('button');
    restart.type = 'button';
    restart.className = 'primary-button';
    restart.textContent = t('ui.result.restart');
    restart.addEventListener('click', () => this.resetLevel());
    actions.append(restart);

    card.append(title, explanation, actions);
    this.appendLogExport(card);
    this.resultContent.append(card);
    if (!this.resultDialog.open) this.resultDialog.showModal();
  }

  showResult(winner, playerRecruits, enemyRecruits) {
    this.lastDialog = { type: 'result', winner, playerRecruits, enemyRecruits };
    this.resultContent.innerHTML = '';
    const card = document.createElement('section');
    card.className = 'modal-card end-card';

    const title = document.createElement('h2');
    title.textContent = t('ui.result.winner', { faction: this.factionName(winner) });

    const explanation = document.createElement('p');
    explanation.textContent = t('ui.result.recruits_explain');

    const grid = document.createElement('div');
    grid.className = 'results-grid';
    grid.append(
      this.recruitColumn(t('ui.result.recruits', { faction: this.factionName('player') }), playerRecruits),
      this.recruitColumn(t('ui.result.recruits', { faction: this.factionName('enemy') }), enemyRecruits)
    );

    const actions = document.createElement('div');
    actions.className = 'result-actions';

    const replay = document.createElement('button');
    replay.type = 'button';
    replay.className = 'primary-button';
    replay.textContent = t('ui.result.replay');
    replay.addEventListener('click', () => this.resetLevel());
    actions.append(replay);

    if (winner === 'player' && this.level.nextLevelId) {
      const next = document.createElement('button');
      next.type = 'button';
      next.className = 'primary-button';
      next.textContent = t('ui.result.next_level');
      next.addEventListener('click', () => {
        const nextLevel = getNextLevel(this.level, { playerBand: this.isTestMode
          ? playerPresetBandForLevel(this.level.nextLevelId, this.level.teams.player)
          : this.nextPlayerBand });
        if (!nextLevel) return;
        if (this.resultDialog.open) this.resultDialog.close();
        this.loadLevel(nextLevel);
      });
      actions.append(next);
    }

    card.append(title, explanation, grid, actions);
    this.appendLogExport(card);
    this.resultContent.append(card);
    if (!this.resultDialog.open) this.resultDialog.showModal();
  }

  recruitColumn(titleText, pieces) {
    const column = document.createElement('div');
    const title = document.createElement('h3');
    title.textContent = titleText;
    column.append(title);

    if (!pieces.length) {
      const empty = document.createElement('p');
      empty.textContent = t('ui.result.none');
      column.append(empty);
      return column;
    }

    const list = document.createElement('ul');
    for (const piece of pieces) {
      const item = document.createElement('li');
      item.textContent = `${piece.fallbackGlyph} ${pieceName(piece)}`;
      list.append(item);
    }
    column.append(list);
    return column;
  }

  factionName(team) {
    const factionId = this.level.teams[team];
    if (factionId === 'green' && this.level.teams.player === this.level.teams.enemy) {
      return t(team === 'player' ? 'ui.faction.green.light' : 'ui.faction.green.dark');
    }
    return factionId ? factionName(factionId) : team;
  }
}

// Importing the controller in Node tests must not start a browser session.
if (typeof document !== 'undefined') new GameApp().start();
