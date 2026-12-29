import 'package:jackjack/models/faq.dart';

final faqs = [
  FAQ(
    question: 'How do I connect?',
    answer:
        'Power on your Jack Jack, enable Bluetooth and allow Bluetooth access. Open Connect Device and choose your Jack Jack. Keep it nearby during setup.',
  ),
  FAQ(
    question: 'Is an internet connection needed?',
    answer:
        'No. Sound levels, settings and alert history work locally over Bluetooth.',
  ),
  FAQ(
    question: 'What triggers a sound alert?',
    answer:
        'Sound above your threshold for about two seconds starts a two-minute event. The app sends one phone notification per event by default.',
  ),
  FAQ(
    question: 'Can I get more than one notification?',
    answer:
        'Turn on Repeat sound alerts in Settings. Jack Jack sends up to three notifications for the same event, about 15 seconds apart while the device stays connected. Each event appears once in history.',
  ),
  FAQ(
    question: 'Does it identify crying or monitor breathing?',
    answer:
        'It measures sound level; it does not classify crying, breathing or movement.',
  ),
  FAQ(
    question: 'Can I listen to live audio?',
    answer:
        'Live listening is not available in this version. The meter shows sound-level readings from your Jack Jack.',
  ),
  FAQ(
    question: 'How should I set the threshold?',
    answer:
        'Compare the meter with normal sounds in your room, then set the threshold on that device’s card. The saved value is confirmed by the Jack Jack. Readings depend on the microphone and calibration.',
  ),
  FAQ(
    question: 'What does Alerts off do?',
    answer:
        'It stops phone notifications, sound and vibration for that Jack Jack. Detected events continue to appear in history while connected.',
  ),
  FAQ(
    question: 'How does battery monitoring work?',
    answer:
        'The device reports a battery estimate. It may still show a percentage on USB power without a battery. The app records one low-battery warning below 20% and rearms after the estimate reaches 25%.',
  ),
  FAQ(
    question: 'Will I receive alerts with the screen locked?',
    answer:
        'Keep Bluetooth and notifications enabled. Turn off Silent Mode and check notification volume to hear alerts. Focus or Do Not Disturb may also silence them. Check the connection after restarting the phone or force-closing the app.',
  ),
  FAQ(
    question: 'What if the device is disconnected?',
    answer:
        'Check Bluetooth and power, then bring the phone closer to reconnect. To remove a device, open Manage device from its Home card or tap Manage on Connect, then choose Forget device. You can rename it from the same menu.',
  ),
  FAQ(
    question: 'How much history is stored?',
    answer:
        'Up to 30 days or the newest 1,000 events, whichever limit is reached first. History is stored on your phone and can be cleared in the app.',
  ),
  FAQ(
    question: 'Is audio recorded or uploaded?',
    answer:
        'The app receives sound-level readings and alert events, not audio recordings. It keeps alert history locally.',
  ),
  FAQ(
    question: 'Where should I place the Jack Jack?',
    answer:
        'Keep the device and charging cables outside your baby’s reach. Follow the supplied hardware instructions. Jack Jack does not replace adult supervision.',
  ),
];
