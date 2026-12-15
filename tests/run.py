"""Run deterministic Luau regressions against blocks extracted from the shipped game scripts."""
import argparse
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--luau', required=True)
parser.add_argument('--compiler', required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
fixtures = root / 'tests'
def block(text, start, end):
    a = text.index(start)
    return text[a:text.index(end, a)]
def run_fixture(name, text, directory):
    path = directory / (name + '.luau')
    path.write_text(text, encoding='utf-8')
    subprocess.run([args.luau, str(path)], check=True)
    print('PASS', name, flush=True)

games = ['deshood', 'zhd', 'silentaim_v2', 'silentaim', 'boomhood']
subprocess.run([args.compiler, '--null', *[str(root / 'games' / (n+'.lua')) for n in games]], check=True)
subprocess.run([args.compiler, '--null', str(root/'loader.lua')], check=True)
with tempfile.TemporaryDirectory(prefix='exora-tests-') as tmp:
    directory = Path(tmp)
    loader = (root/'loader.lua').read_text(encoding='utf-8')
    loader = block(loader, 'local ENV =', 'local function notify')
    run_fixture('loader-detection', (fixtures/'loader.luau').read_text(encoding='utf-8').replace('-- INSERT_LOADER', loader), directory)
    for name in games[:-1]:
        source = (root / 'games' / (name+'.lua')).read_text(encoding='utf-8')
        for dead in ['__ZHD_DEAD', '__SAV2_DEAD', '__SALEGACY_DEAD']:
            source = source.replace(dead, '__DES_DEAD')
        beam = block(source, '    -- Match local visual rays', '    local mouse_remote = nil')
        routing = block(source, '    -- Cache unbound engine methods', '    setreadonly(mt, true)') + '    setreadonly(mt, true)'
        for fixture in ['fire-routing', 'visual-sync']:
            text = (fixtures / (fixture+'.luau')).read_text(encoding='utf-8')
            text = text.replace('-- INSERT_SYNC_BLOCK', beam).replace('-- INSERT_NAMECALL_BLOCK', routing)
            if name == 'deshood' and fixture == 'fire-routing':
                text = text.replace('local HAS_DES_VARIANT = false', 'local HAS_DES_VARIANT = true')
            tactical = ''
            if fixture == 'fire-routing' and name in ('silentaim_v2', 'zhd'):
                tactical = (fixtures/'tactical-origin.luau').read_text(encoding='utf-8')
                if name == 'zhd':
                    tactical = tactical.replace('113928134622362', '138014591158268').replace('72718817924627', '113928134622362').replace('Value=80', 'Value=65').replace('V(80)', 'V(65)').replace('V(75)', 'V(60)').replace('V(90)', 'V(75)').replace('V(90.01)', 'V(75.01)').replace('V(91)', 'V(76)').replace('== 80', '== 65').replace('== 70', '== 55').replace('80-stud', '65-stud')
            text = text.replace('-- INSERT_TACTICAL_CASES', tactical)
            run_fixture(name+'-'+fixture, text, directory)
        if name != 'silentaim':
            state = block(source, '    -- Pure timing state:', '    local TB = "Aim/TB/"')
            trigger = block(source, '    local TB = "Aim/TB/"', '\nend\n\n--')
            trigger = trigger[:trigger.rfind('    end')]
            text = (fixtures / 'trigger.luau').read_text(encoding='utf-8')
            if name == 'deshood':
                text = text.replace('-- INSERT_TRIGGER_STATE',
                    'local triplePending, tripleRunning, tripleTriggerReadyAt = nil, false, 0\n-- INSERT_TRIGGER_STATE')
                text = text.replace('set("Kill Tracking",true)',
                    'triplePending={};tickAt(14.5);assert(shots()==10,"trigger waits for first ammo confirmation")\n'
                    'triplePending=nil;tripleRunning=true;tickAt(14.6);assert(shots()==10,"trigger waits for extra shots")\n'
                    'tripleRunning=false;tripleTriggerReadyAt=14.85;tickAt(14.8);assert(shots()==10,"trigger waits for restored tool")\n'
                    'tickAt(14.86);assert(tbState.player~=nil,"trigger resumes after series settles")\n'
                    'set("Kill Tracking",true)')
            if name == 'zhd':
                text = text.replace('local __DES_DEAD={false}', 'Values["Aim/TB/Tool Check"]=true\nlocal __DES_DEAD={false}')
            if name == 'silentaim_v2':
                text = text.replace('-- INSERT_TRIGGER_STATE', 'local checkOwnGun, ownGun = false, true\nlocal function gunchk() return checkOwnGun end\nlocal function lpHasGun() return ownGun end\n-- INSERT_TRIGGER_STATE')
                text = text.replace('enemy.ko=false;local ff=', 'enemy.ko=false;checkOwnGun=true;ownGun=false;tickAt(9.35);assert(shots()==7,"shared Gun Check");checkOwnGun=false;ownGun=true;local ff=')
            text = text.replace('-- INSERT_TRIGGER_STATE', state).replace('-- INSERT_TRIGGERBOT', trigger)
            run_fixture(name+'-trigger', text, directory)
    des = (root/'games/deshood.lua').read_text(encoding='utf-8')
    triple = block(des, '    -- A real shot from any of the three guns', '    -- ── Triggerbot')
    run_fixture('deshood-triple-shot', (fixtures/'triple-shot.luau').read_text(encoding='utf-8').replace('-- INSERT_TRIPLE', triple), directory)
    source = (root/'games/silentaim_v2.lua').read_text(encoding='utf-8')
    menu = block(source, 'local PAGES =', '-- ---------------------------------------------------------------- game logic')
    checks = block(source, '    -- Migrate v2', '    local SAMPLE_PARTS')
    targeting = block(source, '    local function isAlive', '    local FOV_COLORS')
    text = (fixtures/'v2-checks.luau').read_text(encoding='utf-8')
    text = text.replace('-- INSERT_MENU', menu).replace('-- INSERT_CHECKS', checks).replace('-- INSERT_TARGETING', targeting)
    run_fixture('silentaim-v2-menu-and-checks', text, directory)
    source = (root/'games/boomhood.lua').read_text(encoding='utf-8')
    helpers = block(source, '    -- Validate from the actual weapon origin', '    -- ---------- silent aim (Boom Hood)')
    wrapper = block(source, '        local function candidate(origin, range)', '        GM.getAim = wrapper')
    trigger = block(source, '    -- ---------- triggerbot ----------', '    -- secondary keys')
    friends = block(source, '    local friend = setmetatable', '    -- "teammate"')
    text = (fixtures/'boom.luau').read_text(encoding='utf-8')
    text = text.replace('-- INSERT_HELPERS', helpers).replace('-- INSERT_WRAPPER', wrapper).replace('-- INSERT_BOOM_TRIGGER', trigger).replace('-- INSERT_FRIENDS', friends)
    run_fixture('boom-shot-and-trigger', text, directory)
