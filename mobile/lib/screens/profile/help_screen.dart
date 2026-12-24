import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/ds.dart';

/// Plain-language answers to the questions people ask first: why AERIS wants
/// SMS, what the recovery key is, where their data goes, how to move phones.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = <(String, String)>[
    (
      'How do I add an expense?',
      'Tap the + button. Type it like you would say it ("300 milk", "paid '
          '1200 to amazon"), speak it, scan a receipt, or fill in the form. '
          'AERIS works fully without any bank access.'
    ),
    (
      'Why does AERIS ask for SMS access?',
      'To find bank and UPI alerts and add them for you. It is optional. '
          'The messages are read on your phone, only transaction alerts are '
          'used, and the message text is not uploaded. You can turn it off any '
          'time in Settings.'
    ),
    (
      'What if I do not want to give SMS access?',
      'Choose "Not now" during setup. Add expenses yourself with the + '
          'button, or import a bank statement from Activity → ⋯ → Import bank '
          'statement.'
    ),
    (
      'What is the recovery key?',
      'Your data is locked with your password so that only you can read it, '
          'not even us. If you forget your password, the recovery key is the '
          'only way to open your data again. Save it somewhere safe (a '
          'password manager, or written down). You can make a new one in '
          'Settings → Account and security.'
    ),
    (
      'I forgot my password',
      'Use "Forgot password?" on the login screen to get an email link. After '
          'setting a new password, log in and enter your recovery key once to '
          'reopen your data.'
    ),
    (
      'The reset email did not arrive',
      'Look in your Spam or Promotions folder for a message from '
          '"noreply@…firebaseapp.com" and mark it "Not spam". Make sure you '
          'typed the same email you signed up with. For privacy, AERIS says '
          '"link sent" even when no account exists for that address, so a '
          'typo gives no error. Wait a few minutes, then try again.'
    ),
    (
      'I lost my password and my recovery key',
      'Nobody can recover your data, by design. You can erase it and start '
          'fresh: log in, then choose "Erase data and start fresh". Your '
          'account stays, with an empty vault.'
    ),
    (
      'How do I move to a new phone?',
      'Install AERIS, log in with the same email and password. Your data '
          'unlocks automatically. If you reset your password in between, keep '
          'your recovery key ready.'
    ),
    (
      'Where is my data stored?',
      'On your phone, and in your account in encrypted form so it syncs '
          'between your devices. We cannot read it. Nothing is sold or shared.'
    ),
    (
      'How do I export my data?',
      'Activity → ⋯ → Export to Excel. You can also make an encrypted backup '
          'in Settings.'
    ),
    (
      'How do I delete my account?',
      'Settings → Account and security → Delete account. This permanently '
          'removes everything and cannot be undone.'
    ),
    (
      'Bank SMS stops coming in after a day',
      'Some phones close background apps to save battery. Open your phone '
          'Settings → Apps → AERIS Expense → Battery, and choose '
          '"Unrestricted". On Realme, Xiaomi and Oppo also turn on '
          '"Auto-launch".'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('Quick answers',
              style: Ts.title.copyWith(color: tk.t1)),
          const SizedBox(height: 12),
          for (final (q, a) in _faq)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(q,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: tk.t1)),
                children: [
                  Text(a,
                      style: TextStyle(
                          fontSize: 14, height: 1.45, color: tk.t2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
