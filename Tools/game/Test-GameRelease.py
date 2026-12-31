"""Local tests for the release boundary. No GitHub, editor or real player."""
import argparse
import contextlib
import importlib.util
import io
import json
import os
import subprocess
import sys
from pathlib import Path
import runpy
import tempfile
from threading import Barrier, Lock
import unittest
from unittest.mock import patch
import zipfile

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("deliver", HERE / "Publish-GameRelease.py")
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)
pack = runpy.run_path(str(HERE / "Pack-GameRelease.py"))
player = runpy.run_path(str(HERE / "Test-GamePlayer.py"))


class FacilityPlayerTests(unittest.TestCase):
    def test_transition_keeps_only_its_own_review_sheets(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp).resolve()
            profile, output = folder / 'profile', folder / 'result'
            profile.mkdir()
            output.mkdir()
            filename = 'qa-maintenance.json'
            for suffix in ('', '.leaf-night', '.leaf-desk', '.leaf-platform', '.leaf-platform.tmp',
                           '.leaf-unknown', '.bak', '.review', '.review.leaf-route'):
                (profile / (filename + suffix)).write_text('case' + suffix)
            (profile / 'another.json.leaf-route').touch()
            player['save_transition'](profile, filename, output)
            self.assertEqual({p.name: p.read_text() for p in output.iterdir()},
                             {'transition.json' + suffix: 'case' + suffix
                              for suffix in ('', '.leaf-night', '.leaf-desk', '.leaf-platform')})
            (profile / 'duplicate').mkdir()
            (profile / 'duplicate' / filename).touch()
            with self.assertRaisesRegex(RuntimeError, 'Expected one isolated'):
                player['save_transition'](profile, filename, output)

    def test_triage_walk_requires_departure(self):
        args = argparse.Namespace(case='triage', renderer='forward_plus', gpu=0, profile_loading=False,
                                  captures=True)
        flags = player['arguments'](args, 'run.log', 'run')
        self.assertIn('--step', flags)
        self.assertIn('triage', player['SAVE_CASES'] & player['WALK_CASES'])
        self.assertNotIn('triage', player['RELAY_CASES'])
        notice = 'RELEASE_ENTRY true true test\nFIELD CARE steps=1 shared=false hp=55\n'
        checks = 'MAINTENANCE 87 checks; 0 failures\n'
        finished = 'WALK END 437.1 elapsed 213.5 hp 55.0\n'
        self.assertFalse(player['validate'](args, 'run', 0, notice + checks, None, False))
        self.assertTrue(player['validate'](args, 'run', 0, notice + finished + checks, None, False))
        self.assertFalse(player['validate'](args, 'run', 0, notice + finished + checks.replace('0 failures', '1 failures'), None, False))

    def test_fresh_shift_and_both_peers(self):
        def accepts(case, side, marker):
            return player['validate'](argparse.Namespace(case=case), side, 0,
                                      'RELEASE_ENTRY true true test\n' + marker, None, False)

        checks = 'MAINTENANCE 9 checks; 0 failures'
        host = 'RELAY_END side=host checks=8 failures=0'
        guest = 'RELAY_END side=guest checks=7 failures=0'
        for case in ('compass', 'ward', 'stamp'):
            self.assertIn(case, player['SAVE_CASES'])
            self.assertNotIn(case, player['RELAY_CASES'])
            self.assertTrue(accepts(case, 'run', checks))
            self.assertFalse(accepts(case, 'run', host))
        self.assertIn('counter', player['SAVE_CASES'] & player['RELAY_CASES'])
        self.assertTrue(accepts('counter', 'host', host))
        self.assertTrue(accepts('counter', 'guest', guest))
        self.assertFalse(accepts('counter', 'guest', host))
        self.assertFalse(accepts('counter', 'host', checks))


class RouteEvidenceTests(unittest.TestCase):
    def test_pause_render_between_save_click_and_disk_receipt(self):
        frame = runpy.run_path(str(HERE / 'Route-Evidence.py'))['pause_frame']
        path = 'report/route-save.json'
        saved = ['PASS normal pause menu opens for route checkpoint', 'PASS actual pause menu exposes Save',
                 'PASS actual saved route contains host identity, pose and current event',
                 'PASS can open route checkpoint: ' + path, 'PASS wrote real route checkpoint: ' + path]
        pause = dict(paused=True, modal='pause', event='E-02', model_seconds=2539.25)
        marker = 'EXPERIENCE_MILESTONE ' + json.dumps(pause)
        self.assertEqual(frame([marker] + saved, path), pause)
        self.assertEqual(frame(saved[:2] + [marker] + saved[2:], path), pause)
        for bad in (saved[1:], saved[:1] + saved[2:], saved[:2] + saved[3:], saved[:3] + saved[4:],
                    saved[:2] + ['PASS unrelated'] + saved[2:], saved[:2] + [saved[3], saved[2], saved[4]],
                    saved[:2] + [marker.replace('true', 'false')] + saved[2:]):
            with self.assertRaises(ValueError):
                frame([marker] + bad, path)

    def test_installed_chain_discloses_interruptions_and_mixed_clocks(self):
        verify = runpy.run_path(str(HERE / 'Verify-GamePackage.py'))['check_playtests']
        original = dict(launch=True, fiveDayMenuStart=True, freshCampaignToFacility=True, localNetwork=True)
        verify(original)
        rows = [dict(start='menu', end='D5-01', checks=20, failures=1, qaSpeed=1),
                dict(start='D5-01', end='E-01', checks=10, failures=0, qaSpeed=1,
                     checkpoint='event-save', retested=1),
                dict(start='E-01', end='facility', checks=40, failures=0, qaSpeed=5,
                     ticks=300, wallUs=1200000, simSeconds=5, checkpoint='endpoint-save', retested=0)]
        resumed = dict(original, freshCampaignToFacility=False, routeMode='checkpoint-resumed', routeChecks=69,
                       routeSegments=rows, qaSpeed='mixed', routeTiming='mixed', bootSpeed=1, lobbySpeed=1)
        verify(resumed)
        for bad in (dict(freshCampaignToFacility=True), dict(localNetwork=False), dict(routeTiming='realtime'),
                    dict(routeSegments=rows[:2]), dict(routeSegments=rows[::2]), dict(routeChecks=70)):
            with self.assertRaises(ValueError):
                verify(resumed | bad)
        for i, bad in ((1, dict(retested=0)), (2, dict(simSeconds=1)), (2, dict(failures=1)), (0, dict(path='private'))):
            trial = rows.copy()
            trial[i] = trial[i] | bad
            with self.assertRaises(ValueError):
                verify(resumed | dict(routeSegments=trial))

    def test_intake_record_cannot_hide_a_runner_failure_or_move_to_another_stage(self):
        verify = runpy.run_path(str(HERE / 'Verify-GamePackage.py'))['check_playtests']
        issue = dict(runnerPassed=False, runnerError='ERROR: Parameter "material" is null.',
                     releaseDecision='non-blocking-intake-material', materialQueries=4)
        head = dict(start='menu', end='E-02', checks=7, failures=0, qaSpeed=1)
        tail = dict(start='E-02', end='facility', checks=10, failures=0, qaSpeed=1,
                    retested=0, checkpoint='endpoint-save')
        report = dict(launch=True, fiveDayMenuStart=True, localNetwork=True, freshCampaignToFacility=False,
                      routeMode='checkpoint-resumed', routeChecks=17, qaSpeed=1, bootSpeed=1, lobbySpeed=1,
                      routeTiming='realtime')
        verify(dict(report, routeSegments=[head, tail | issue]))
        for bad in (dict(runnerPassed=True), dict(runnerError='SCRIPT ERROR:'), dict(materialQueries=3)):
            with self.assertRaises(ValueError):
                verify(dict(report, routeSegments=[head, tail | issue | bad]))
        with self.assertRaises(ValueError):
            verify(dict(report, routeSegments=[head | issue, tail]))

    def test_station_retest_requires_ordered_phone_walk_and_boarding_from_the_low_charge_save(self):
        evidence = runpy.run_path(str(HERE / 'Route-Evidence.py'))
        done = dict(answer=True, batch=True, medical=True, route=True, terminal=True)
        trip = dict(medical=dict(token='host', treated=True), observed_train=False,
                    boarded=False, departed=False, manifest={})
        story = dict(event='E-02', done=done, injury=dict(token='host'), world=dict(evacuation=trip))
        phone = dict(level=23.73, source='')
        save = dict(stage='home', members={'host': {}}, phone_profiles={'host': phone}, five_day=story)
        failure = evidence['STATION_CHARGER_FAILURE']
        before = (dict(endpoint='E-02', failures=[failure], done=done), [], {})
        lines = ['PASS ' + label for label in evidence['STATION_MAP_CHECKS']]

        def check(rows, kind='endpoint-save'):
            evidence['retest'](before, ({}, rows, dict(checkpoint=kind)), save)

        check(lines)
        for i in range(len(lines)):
            with self.assertRaises(ValueError):
                check(lines[:i] + lines[i + 1:])
        with self.assertRaises(ValueError):
            check(lines[::-1])
        with self.assertRaises(ValueError):
            check(lines, 'event-save')
        for obj, key, value in ((phone, 'level', 26), (phone, 'source', 'charger_1'), (trip, 'boarded', True),
                                (trip, 'observed_train', True), (story, 'event', 'D4-03')):
            with patch.dict(obj, {key: value}), self.assertRaises(ValueError):
                check(lines)
        before[0]['endpoint'] = 'D4-03'
        with self.assertRaises(ValueError):
            check(lines)
        check(['PASS ' + failure])

    def test_retest_must_actually_pass_at_the_resumed_event(self):
        retest = runpy.run_path(str(HERE / 'Route-Evidence.py'))['retest']
        before = (dict(endpoint='E-01', failures=['pedal rides the opening original leaf']), [], {})
        passed = 'PASS pedal rides the opening original leaf'
        later = 'EXPERIENCE_MILESTONE {"stage":"home","event":"E-02"}'
        retest(before, ({}, [passed, later], {}), {})
        for rows in ([later, passed], ['PASS unrelated', later], ['FAIL pedal rides the opening original leaf']):
            with self.assertRaises(ValueError):
                retest(before, ({}, rows, {}), {})


class PlayerTimingTests(unittest.TestCase):
    def test_native_clock_is_per_peer_and_checks_fixed_steps(self):
        sample = dict(run='a' * 32, side='guest', ticks=300, invalid_ticks=0, time_scale=5,
                      physics_ticks_per_second=300, sim_seconds=5, wall_us=1200000)
        marker = 'QA_CLOCK ' + json.dumps(sample) + '\n'
        self.assertEqual(player['read_clock'](marker * 2), sample)
        self.assertIsNone(player['read_clock'](marker + 'QA_CLOCK {}\n'))
        self.assertTrue(player['native_clock'](sample, 'guest'))
        self.assertFalse(player['native_clock'](sample, 'host'))
        for bad in [dict(invalid_ticks=1), dict(time_scale=1), dict(physics_ticks_per_second=60),
                    dict(ticks=0), dict(sim_seconds=1)]:
            self.assertFalse(player['native_clock'](sample | bad, 'guest'))

    def test_native_route_rejects_manual_ticks_and_relabelled_reports(self):
        clock = dict(run='a' * 32, ticks=900)
        scheduler = dict(mode='native_5x_from_entry', manual_game_steps=0, suspended_game_ticks=0,
                         game_physics_enabled=True, chapter_process_enabled=True, engine_physics_frames_since_switch=400)
        route = dict(qa_timing='native_5x', qa_run=clock['run'], time_scale=5, physics_ticks_per_second=300,
                     qa_scheduler=scheduler, steps=300, failed_resume=False, stop_after_task='', checks=42,
                     stop_requested='facility', endpoint='facility', resume_checkpoint='', resume_file='')
        log = 'PASS fresh run uses the actual interactive menu\nFIVE_DAY_CONTINUOUS 42 checks 0 failures event=E-02'
        self.assertTrue(player['native_route'](route, clock, log, True))
        for bad in [dict(qa_timing='accelerated'), dict(qa_timing='realtime'), dict(qa_run='b' * 32),
                    dict(qa_scheduler=scheduler | dict(mode='manual_accelerated_or_initialization')),
                    dict(qa_scheduler=scheduler | dict(manual_game_steps=1)),
                    dict(qa_scheduler=scheduler | dict(suspended_game_ticks=1))]:
            self.assertFalse(player['native_route'](route | bad, clock, log, True))

    def test_close_cases_require_the_requested_view_and_complete_teardown(self):
        notice = 'RELEASE_ENTRY true true test\n'
        finish = 'CLOSE_DESKTOP_MS 30 failures=0\nCLOSE_TREE_MS 1630 failures=0 spans_ms={}\n'
        for case, option, key in [('close-home', '--apartment', 'apartment_2'),
                                  ('close-read', '--during-read', 'preset_2')]:
            args = argparse.Namespace(case=case, renderer='forward_plus', gpu=0, captures=False)
            flags = player['arguments'](args, 'run.log', 'run')
            for flag in (option, '--profile-loading', '--prepared'):
                self.assertIn(flag, flags)
            reading = 'true' if case == 'close-read' else 'false'
            sample = 'QUALITY_CLOSE {"during_read":%s,"errors":[],"times":{"%s":[{},{}]}}\n' % (reading, key)
            for body in (sample, sample.replace(key, 'other') + finish, sample.replace(reading, 'null') + finish,
                         sample + finish.replace('1630 failures=0', '1630 failures=1')):
                self.assertFalse(player['validate'](args, 'run', 0, notice + body, None, False))
            self.assertTrue(player['validate'](args, 'run', 0, notice + sample + finish, None, False))
        args = argparse.Namespace(case='cancel')
        for marker, ok in [('checks=0 failures=0', False), ('checks=12 failures=1', False),
                           ('checks=12 failures=0', True)]:
            self.assertEqual(player['validate'](args, 'run', 0, notice + 'CANCEL_STEPS ' + marker, None, False), ok)

    def test_catalog_checks_data_and_compiled_items(self):
        args = argparse.Namespace(case='catalog', renderer='forward_plus', gpu=None, profile_loading=False, captures=False,
                                  expect_catalog=['D1-01', '试验标题', 'flashlight', '934'])
        flags = player['arguments'](args, 'run.log', 'run')
        self.assertIn('--headless', flags)
        self.assertIn('--event-id=D1-01', flags)
        self.assertIn('--item-id=flashlight', flags)
        self.assertNotIn('试验标题', flags)
        self.assertNotIn('934', flags)
        notice = 'RELEASE_ENTRY true true game\n'
        row = 'RUNTIME_CATALOG {"event":"D1-01","title":"试验标题","item":"flashlight","price":934}\n'
        for bad in ['', row.replace('934', '39'), row.replace('试验标题', '旧标题'),
                    row.replace('D1-01', 'D1-02'), row.replace('flashlight', 'battery'), 'RUNTIME_CATALOG {x}']:
            self.assertFalse(player['validate'](args, 'run', 0, notice + bad, None, False))
        self.assertTrue(player['validate'](args, 'run', 0, notice + row, None, False))

    def test_retire_player_links(self):
        busy = PermissionError('image still mapped')
        busy.winerror = 32
        with contextlib.ExitStack() as stack:
            folder = player['PlayerDirectory']()
            stack.callback(folder.cleanup)
            pause = stack.enter_context(patch('time.sleep'))
            clean = stack.enter_context(patch.object(tempfile.TemporaryDirectory, 'cleanup'))
            clean.side_effect = [busy, None]
            folder.cleanup()
            self.assertEqual(clean.call_count, 2)
            pause.assert_called_once()
            clean.side_effect = PermissionError('denied')
            with self.assertRaisesRegex(PermissionError, 'denied'):
                folder.cleanup()
            self.assertEqual(clean.call_count, 3)
            clean.side_effect = busy
            with self.assertRaisesRegex(PermissionError, 'image still mapped'):
                folder.cleanup()
            self.assertLess(clean.call_count, 12)

    @unittest.skipUnless(os.name == 'nt', 'Windows process memory')
    def test_peer_memory_samples(self):
        # Keep the child alive with stdin; do not look it up again by PID.
        with subprocess.Popen([sys.executable, '-c', 'input()'], stdin=subprocess.PIPE) as child:
            peers = {'guest': (None, child, [])}
            try:
                row, = player['memory_sample'](peers)
                stamp, side, working, peak, private, faults, committed, limit, available = row
                self.assertEqual(side, 'guest')
                self.assertGreater(stamp, 0)
                self.assertGreaterEqual(peak, working)
                self.assertGreater(min(working, private, committed, limit, available), 0)
                self.assertGreaterEqual(faults, 0)
                self.assertLessEqual(committed, limit)
            finally:
                child.communicate(b'\n', timeout=10)
            self.assertEqual(list(player['memory_sample'](peers)), [])

    def test_entry_only_carries_graphics_and_room_coverage(self):
        with tempfile.TemporaryDirectory() as folder:
            before = Path(folder).resolve() / 'before'
            after = before.with_name('after')
            root = before / 'game' / 'vulkan'
            root.mkdir(parents=True)
            files = ['floor-room-views.cache', 'pipelines.forward_plus.gpu.cache']
            for name in [*files, 'other.cache', 'save.json', 'preferences.cfg']:
                (root / name).write_text('fixture', encoding='utf8')
            player['copy_graphics_cache'](before, after)
            self.assertEqual(sorted(p.name for p in after.rglob('*') if p.is_file()), files)

    def test_entry_waits_preserve_order_and_missing_stages(self):
        log = ('BOOT_SERVICE_WAIT_MS 95.75\r\n'
               'MATERIAL_QUEUE count=62 ms=713 stage=home\r\n'
               'MATERIAL_QUEUE count=0 ms=0 stage=player\r\n'
               'CLOSE_PROFILE {"desktop_and_render_stop":15.6,"final_sync":11}\r\n')
        report = player['entry_diagnostics'](log, {'shadow_batches': {'prepared_meshes': 121, 'surface_reads': 0}})
        self.assertEqual(report, dict(boot_service_wait_ms=95.75, desktop_and_render_stop_ms=15.6,
                                     shadow_batches=dict(prepared_meshes=121, surface_reads=0),
                                     material_waits=[dict(stage='home', peak_pending=62, wait_ms=713),
                                                     dict(stage='player', peak_pending=0, wait_ms=0)]))
        old = player['entry_diagnostics']('MATERIAL_QUEUE count=4 ms=14\n', {})
        self.assertEqual(old, dict(material_waits=[dict(stage=None, peak_pending=4, wait_ms=14)]))
        self.assertEqual(player['entry_diagnostics']('GODOT READY\n', {}), {})

    def test_clock_requires_real_motion_and_the_requested_desk_path(self):
        args = argparse.Namespace(case='clock', renderer='forward_plus', gpu=None, captures=False,
                                  save=None, traffic=False, linger_ms=0)
        notice = 'RELEASE_ENTRY true true test\n'
        times = dict(cache='res://assets/prepared/startup_forward_plus.res', event='D1-01',
                     menu_ms=2600, play_ms=14200, moved_ms=14257, walk_m=.09)

        def accepted(**updates):
            log = notice + 'ENTRY_CLOCK ' + json.dumps(dict(failures=[], times=dict(times, **updates)))
            return player['validate'](args, 'run', 0, log, None, False)

        self.assertTrue(accepted())
        self.assertFalse(accepted(walk_m=0))
        self.assertFalse(accepted(cache=''))
        self.assertFalse(accepted(chooser_ms=800))
        args.save = 'fixture.json'
        self.assertFalse(accepted())
        times.update(event='D1-02', chooser_ms=800, spawn_error_m=.02)
        self.assertTrue(accepted())
        args.traffic, args.linger_ms, args.captures = True, 15000, True
        flags = player['arguments'](args, 'run.log', 'run')
        for flag in ('--traffic', '--linger-ms=15000', '--clock-photo', '--verbose', '--prepared'):
            self.assertIn(flag, flags)
        self.assertFalse(accepted())
        times.update(actions={'n': 16}, settings_0_ms=78, settings_1_ms=76)
        self.assertFalse(accepted())
        self.assertTrue(accepted(idle={'n': 24}))

    def test_desk_compilation_is_not_a_boot_wait(self):
        log = ('ENTRY_CATALOG engine_ms=6420 target=home\r\n'
               'LOAD_SPAN desk_services/scripts 6942.75 ms\n'
               'LOAD_SPAN desk_services/world 4.1 ms\n'
               'ENTRY_STORY_JOIN wait_ms=0.002 scripts=36\r\n')
        self.assertEqual(player['entry_diagnostics'](log, {}),
                         dict(catalog_engine_ms=6420, catalog_stage='home',
                              desk_reader_span_ms=6942.75, story_join_ms=.002))
        self.assertEqual(player['entry_diagnostics']('ENTRY_CATALOG engine_ms=4060 target=facility\n', {}),
                         dict(catalog_engine_ms=4060, catalog_stage='facility'))

    def test_profiled_close(self):
        marker = 'CLOSE_CLOCK_UNIX_MS 11000 12600\r\n'
        samples = [(12400, 100, 1500), (12900, 180, 1900), (13400, 200, 2700)]
        result = player['process_timing']((1000, 15000, 240, 4800), marker * 2, samples=samples)
        self.assertEqual(result['durationMs'], 14000)
        self.assertEqual(result['closeToSyncMs'], 1600)
        self.assertEqual(result['afterFinalSyncMs'], 2400)
        self.assertEqual(result['closeToExitMs'], 4000)
        self.assertEqual(result['afterSyncSample'], dict(delayMs=300, wallMs=2100,
                                                        kernelCpuMs=60, userCpuMs=2900))

    def test_direct_boot_and_independent_peers(self):
        timing = player['process_timing']
        boot = timing((1000, 15000, 240, 4800), 'FLOOR_PROTOCOL_READY ', posted=13250)
        self.assertEqual(boot['wmCloseToExitMs'], 1750)
        self.assertNotIn('afterFinalSyncMs', boot)
        for exit_ms in (4100, 9800):
            result = timing((1000, exit_ms, 0, 0), 'RELAY_END')
            self.assertEqual(result['durationMs'], exit_ms - 1000)
            self.assertNotIn('closeToExitMs', result)

    def test_never_invent_a_tail(self):
        self.assertIn('error', player['process_timing'](None, ''))
        times = (1000, 5000, 80, 600)
        marker = 'CLOSE_CLOCK_UNIX_MS 4730 4980\n'
        short = player['process_timing'](times, marker, samples=[(4620, 60, 510)])
        self.assertEqual(short['afterFinalSyncMs'], 20)
        self.assertNotIn('afterSyncSample', short)
        for bad in ('4200 5190', '4840 4800', '900 3500', '4300 4600\n' + marker):
            result = player['process_timing'](times, 'CLOSE_CLOCK_UNIX_MS ' + bad)
            self.assertIn('error', result)
            self.assertNotIn('afterFinalSyncMs', result)


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="fp-release-test-")
        self.addCleanup(tmp.cleanup)
        self.storage = Path(tmp.name).resolve()
        self.root = self.storage / "FloorProtocol"
        self.root.mkdir()
        self.file = self.root / "FloorProtocol.pck"
        self.file.write_bytes(bytes(range(256)) * 85)
        (self.root / "build-manifest.json").write_bytes(b"{}")
        self.inventory = dict(files=[dict(file=self.file.name)])
        self.details = dict(name="Preview", body="one\ntwo", target_commitish="1" * 40,
                            tag_name="v1.0.0-dev.1", prerelease=True)

    def write(self, extra=False):
        with contextlib.redirect_stdout(io.StringIO()):
            with contextlib.closing(pack["Volumes"](self.storage / "Test.zip", limit=2557)) as split:
                with zipfile.ZipFile(split, "w") as archive:
                    for path in self.root.iterdir():
                        archive.write(path, "FloorProtocol/" + path.name)
                    if extra:
                        archive.writestr("FloorProtocol/player-save.json", "test")
        return sorted(self.storage.glob("Test.zip.*"))

    def test_slow_link_volumes(self):
        self.assertEqual(pack["Volumes"](self.file).limit, 1800 * 1024**2)
        self.assertEqual(pack["part_bytes"]("456"), 478150656)
        for size in ("0", "-1", "2048"):
            with self.subTest(size=size), self.assertRaises(argparse.ArgumentTypeError):
                pack["part_bytes"](size)
        with contextlib.redirect_stdout(io.StringIO()):
            with contextlib.closing(pack["Volumes"](self.storage / "Slow.zip", pack["part_bytes"]("1"))) as parts:
                parts.write(b"a" * (1024**2 - 1))
                parts.write(b"bcd")
        self.assertEqual((self.storage / "Slow.zip.001").stat().st_size, 1024**2)
        self.assertEqual((self.storage / "Slow.zip.002").read_bytes(), b"cd")

    def test_across_parts_and_tail(self):
        parts = self.write()
        self.assertGreater(len(parts), 2)
        release.check_zip(parts, self.root, self.inventory)
        self.file.write_bytes(b"x" * self.file.stat().st_size)
        with self.assertRaisesRegex(ValueError, "Data differs"):
            release.check_zip(parts, self.root, self.inventory)

    def test_reject_unlisted(self):
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            release.check_zip(self.write(extra=True), self.root, self.inventory)

    def test_reader_rejects_extra_download_bytes(self):
        with self.assertRaisesRegex(ValueError, "trailing"):
            release.compare(io.BytesIO(self.file.read_bytes() + b"!"), self.file)

    def check_stream(self, replies):
        offsets = []

        class Download:
            def __init__(self, args, stdout):
                offsets.append(next((v for v in args if v.startswith("Range:")), ""))
                data, self.status = replies.pop(0)
                self.stdout = io.BytesIO(data)

            def __enter__(self):
                return self

            def __exit__(self, *args):
                self.stdout.close()

            def wait(self):
                return self.status

            def terminate(self):
                self.status = -1

        with patch.object(release.subprocess, "Popen", Download), contextlib.redirect_stdout(io.StringIO()):
            release.read_back({"id": 17}, self.file)
        self.assertFalse(replies)
        return offsets

    def test_resume_interrupted_readback(self):
        data = self.file.read_bytes()
        self.assertEqual(self.check_stream([(data[:103], 1), (data[103:901], 0), (data[901:], 0)]),
                         ["", "Range: bytes=103-", "Range: bytes=901-"])

    def test_reject_bad_resume(self):
        data = self.file.read_bytes()
        for reason, replies in [
                ("Data differs", [(data[:107], 1), (data[:100], 0)]),
                ("trailing", [(data[:93], 1), (data[93:] + b"!", 0)]),
                ("Incomplete", [(data[:3], 1), (b"", 1)]),
                ("Incomplete", [(data[i:i+1], 1) for i in range(4)]),
                ("Failed", [(data, 1)])]:
            with self.subTest(reason=reason), self.assertRaisesRegex(ValueError, reason):
                self.check_stream(replies)

    def test_partial_draft_and_public_retry(self):
        parts = {p.name: p for p in self.write()}
        history = []
        info = dict(id=39, assets=[], html_url="preview", **self.details)
        release_url = release.API + "/39"

        def request(method, url, **payload):
            if method == "POST":
                self.assertEqual(url, release.API)
                self.assertTrue(payload["draft"])
                history.append("create")
                info.update(payload)
            elif method == "PATCH":
                self.assertEqual(url, release_url)
                self.assertEqual(len(info["assets"]), len(parts))
                self.assertFalse(payload["draft"])
                self.assertEqual(payload["tag_name"], self.details["tag_name"])
                self.assertEqual(payload["target_commitish"], self.details["target_commitish"])
                history.append("publish")
                info.update(payload, published_at="today")
            else:
                self.assertEqual((method, url), ("GET", release_url))
            return info.copy()

        def upload(args, check):
            self.assertTrue(check)
            self.assertEqual(args[:3], ["gh", "release", "upload"])
            self.assertNotIn("--clobber", args)
            part = Path(args[4])
            if len(info["assets"]) == 1 and "retry" not in history:
                raise OSError("interrupted")
            history.append(part.name)
            info["assets"].append(dict(name=part.name, size=part.stat().st_size, state="uploaded"))

        def find(_tag):
            return info.copy() if history else None

        with patch.object(release, "check_refs", return_value=None), patch.object(release, "request", request), \
                patch.object(release, "find_release", find), patch.object(release, "read_back") as fetch, \
                patch.object(release.subprocess, "run", upload), contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(ValueError):
                release.deliver(self.details, parts, publish=False)
            self.assertFalse(history)
            with self.assertRaisesRegex(OSError, "interrupted"):
                release.deliver(self.details, parts, publish=True)
            self.assertTrue(info["draft"])
            info["assets"][0]["state"] = "starter"
            with self.assertRaisesRegex(ValueError, "attachment"):
                release.deliver(self.details, parts, publish=True)
            info["assets"][0]["state"] = "uploaded"
            history.append("retry")
            release.deliver(self.details, parts, publish=True)
            self.assertEqual(fetch.call_count, len(parts) + 1)
            self.assertEqual(history, ["create", next(iter(parts)), "retry", *list(parts)[1:], "publish"])
            before = list(history)
            release.deliver(self.details, parts, publish=True)
            self.assertEqual(before, history)
            self.assertEqual(fetch.call_count, 2 * len(parts) + 1)
            info["target_commitish"] = "3" * 40
            with self.assertRaisesRegex(ValueError, "target_commitish"):
                release.deliver(self.details, parts, publish=True)
            self.assertEqual(before, history)

    def test_parallel_failure_resume_and_readback(self):
        parts = {p.name: p for p in self.write()[:3]}
        missing = next(iter(parts))
        info = dict(id=39, assets=[], draft=True, html_url="preview", **self.details)
        sent, received = [], []
        lock = Lock()
        uploads = Barrier(3, timeout=10)
        downloads = Barrier(3, timeout=10)

        def request(method, url, **payload):
            if method == "PATCH":
                self.assertTrue(info["draft"])
                self.assertCountEqual(sent, parts)
                self.assertEqual(payload["target_commitish"], self.details["target_commitish"])
                info.update(payload, published_at="today")
            else:
                self.assertEqual(method, "GET")
            return info.copy()

        def upload(args, check):
            self.assertTrue(check)
            self.assertNotIn("--clobber", args)
            self.assertTrue(info["draft"])
            part = Path(args[4])
            if uploads:
                uploads.wait()  # All three transfers must actually overlap.
                if part.name == missing:
                    raise OSError("interrupted")
            else:
                self.assertCountEqual(received, parts.keys() - {missing})
            with lock:
                sent.append(part.name)
                info["assets"].append(dict(name=part.name, state="uploaded", size=part.stat().st_size))

        def download(asset, part):
            self.assertEqual(part.name, asset["name"])
            if not info["draft"]:
                downloads.wait()
            with lock:
                received.append(part.name)

        with patch.object(release, "check_refs", return_value=None), patch.object(release, "request", request), \
                patch.object(release, "find_release", return_value=info), patch.object(release, "read_back", download), \
                patch.object(release.subprocess, "run", upload), contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaisesRegex(OSError, "interrupted"):
                release.deliver(self.details, parts, publish=True, workers=3)
            self.assertTrue(info["draft"])
            self.assertCountEqual(sent, parts.keys() - {missing})
            uploads = None
            with patch.object(release, "read_back", side_effect=ValueError("Data differs")), \
                    self.assertRaisesRegex(ValueError, "Data differs"):
                release.deliver(self.details, parts, publish=True, workers=2)
            self.assertTrue(info["draft"])
            self.assertNotIn(missing, sent)
            release.deliver(self.details, parts, publish=True, workers=3)
            self.assertFalse(info["draft"])
            self.assertCountEqual(received[-3:], parts)
            with patch.object(release, "read_back", side_effect=ValueError("Incomplete download")), \
                    self.assertRaisesRegex(ValueError, "Incomplete download"):
                release.deliver(self.details, parts, publish=False, workers=2)
            self.assertCountEqual(sent, parts)


if __name__ == "__main__":
    unittest.main()
