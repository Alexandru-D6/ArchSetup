import importlib.machinery
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import Mock, call, patch


class PrinterTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        path = Path(__file__).resolve().parents[2] / 'roles/desktop/files/desktop-printers'
        loader = importlib.machinery.SourceFileLoader('printers', str(path))
        spec = importlib.util.spec_from_loader(loader.name, loader)
        cls.printers = importlib.util.module_from_spec(spec)
        try:
            loader.exec_module(cls.printers)
        except ImportError as error:
            raise unittest.SkipTest(f'Printer bindings are required: {error}') from None

    def test_create_uses_authorized_cups_operations_and_rejects_existing_queue(self):
        connection = Mock()
        connection.getPrinters.return_value = {}
        value = dict(id='Office', uri='ipp://printer.local/ipp/print', driver='everywhere')
        with patch.object(self.printers, 'authorize') as authorize:
            self.printers.add_printer(connection, value)
            self.assertEqual(authorize.call_args_list, [
                call('PrinterAdd', '(sssss)', 'Office', value['uri'], 'everywhere', 'Office', ''),
                call('PrinterSetEnabled', '(sb)', 'Office', True),
                call('PrinterSetAcceptJobs', '(sbs)', 'Office', True, ''),
            ])
            connection.getPrinters.return_value = {'office': {}}
            authorize.reset_mock()
            with self.assertRaisesRegex(ValueError, 'already uses that name'):
                self.printers.add_printer(connection, value)
            authorize.assert_not_called()

    def test_jobs_are_scoped_to_the_current_users_cups_queue(self):
        connection = Mock()
        connection.getDefault.return_value = 'Office'
        connection.getPrinters.return_value = {'Office': {'printer-state': self.printers.cups.IPP_PRINTER_STOPPED}}
        connection.getJobs.return_value = {5: {'job-state': self.printers.cups.IPP_JOB_HELD}}
        state = self.printers.queue_state(connection)
        connection.getJobs.assert_called_once_with(my_jobs=True)
        self.assertTrue(state['printers'][0]['paused'])
        self.printers.apply(connection, state, 'release', {'id': 5})
        connection.setJobHoldUntil.assert_called_once_with(5, 'no-hold')
        with self.assertRaisesRegex(ValueError, 'no longer available'):
            self.printers.apply(connection, state, 'cancel', {'id': 7})
        connection.cancelJob.assert_not_called()
