# زاد المحظرة — Zad Al-Mahdara

<p align="center">
  <img src="assets/images/zad_al_mahdara_logo.png" alt="شعار زاد المحظرة — Zad Al-Mahdara" width="150">
</p>

زاد المحظرة هو مساحة عمل عربية أولاً للفرق الصغيرة والمحاظر: ينظم الأدوار اليومية، الأعضاء، المشتريات، الميزانيات، الإشعارات والتواصل في مكان واحد. يساعد الفريق على العمل من دون جداول مبعثرة أو أدوار منسية أو MRU غامضة الاختفاء.

<p align="center">
  <strong>تنظيم بسيط وذكي لميزانية الفرق، المشتريات، الأدوار اليومية والتواصل.</strong><br>
  A simple and smart way to organize team budgets, purchases, daily turns, and communication.<br>
  Une manière simple et intelligente d’organiser les budgets, les achats, les tours quotidiens et la communication d’équipe.
</p>

<p align="center">
  <a href="https://www.zad-al-mahdara.online/">Production</a> ·
  <a href="#العربية">العربية</a> ·
  <a href="#english">English</a> ·
  <a href="#français">Français</a>
</p>

![Flutter Web](https://img.shields.io/badge/Flutter-Web-02569B?logo=flutter&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL-3ECF8E?logo=supabase&logoColor=white)
![PWA](https://img.shields.io/badge/App-PWA-5A0FC8)
![Release](https://img.shields.io/badge/release-v1.0.0-0B6E4F)

## العربية

### ما هو تطبيق زاد المحظرة؟

زاد المحظرة تطبيق ويب تقدّمي (PWA) موجّه للفرق والمحاظر والطلاب، يساعد على تنظيم الحياة اليومية المشتركة بهدوء ووضوح. الفكرة بسيطة: يعرف الفريق من عليه الدور، ماذا تم شراؤه، كم صُرف، وما الرسائل التي تحتاج إلى انتباه — من دون تحويل وجبة الغداء إلى اجتماع لجنة. 😄

### المشكلة التي يحلها

عندما تُدار الأدوار والمشتريات والميزانية في محادثات متفرقة، تضيع التفاصيل: من عليه دور الفطور؟ هل تم شراء الحليب؟ أين ذهب مبلغ صغير من الميزانية؟ يجمع التطبيق هذه التدفقات في مكان واحد، مع سجل واضح وتحديثات موثوقة.

### لمن صُمّم؟

لطلاب المحاظر والفرق الصغيرة التي تتشارك الوجبات أو المشتريات، وللقادة والأعضاء الذين يحتاجون إلى تنظيم عملي يعمل على الهاتف والاتصال الضعيف.

### المزايا الأساسية

| المجال | ما يقدمه التطبيق |
| --- | --- |
| 👥 إدارة الفرق | إنشاء الفرق، ترتيب الأعضاء، ودعم الأعضاء المسجلين والأعضاء اليدويين. |
| 🔄 الأدوار اليومية | تدوير الدور بين الأعضاء، مع كلمات الفطور والغداء والعشاء، وتأكيد عام عبر واتساب لمن لا يملكون حساباً. |
| 💰 الميزانية والمصروفات | خطط الميزانية، المصروفات اليدوية، الاشتراكات، والمجاميع الموثوقة. |
| 🛒 المشتريات | مشتريات يومية/متكررة، سجل متداخل لكل عملية، وحذف دائم فردي أو جماعي. لا تختفي الأرقام في مكان غامض. |
| 💬 التواصل | رسائل الفريق، محادثات طلبات الانضمام، والإعلانات. |
| 🔔 الإشعارات | إشعارات مجمعة حسب النوع، حالات قراءة، عدادات، وتنقل مباشر إلى السياق المناسب. |
| 🛡️ الأمان | مصادقة PIN مخصصة، استرجاع PIN منسي، جلسات قابلة للإبطال، وفصل جهات اتصال الدعم عن الإدارة. |

يدعم الواجهة العربية من اليمين إلى اليسار، ويهدف إلى العمل على شاشات صغيرة تبدأ من 320px.

### رحلة استخدام نموذجية

1. ينشئ القائد فريقاً ويرتب الأعضاء.
2. يحدد التطبيق صاحب الدور التالي للفطور أو الغداء أو العشاء.
3. يضيف الفريق ميزانية ومصروفات أو مشتريات متكررة.
4. يؤكد العضو المسجل أو العضو الخارجي العملية، ويمكن استخدام رابط واتساب عند الحاجة.
5. يراجع الفريق السجل، الإشعارات، الرسائل، والإعلانات في وقت واحد.

### كيف يعمل في 60 ثانية؟

```text
إنشاء فريق → إضافة أعضاء مسجلين أو يدويين → ترتيب الأعضاء
→ بدء دور اليوم → إشعار داخل التطبيق أو واتساب → تأكيد الإكمال
→ متابعة المشتريات والمصروفات والاشتراكات والإشعارات والسجل
```

### الأمان والخصوصية

- لا يستخدم التطبيق Supabase Auth؛ بل يستخدم جلسات مخصصة مع `session_token`.
- الواجهة الأمامية تستدعي PostgreSQL عبر RPC فقط؛ لا توجد قراءات مباشرة للجداول.
- تظل RLS مفعّلة، والمنح المباشرة للجداول مسحوبة.
- تُخزّن كلمات PIN كقيم مجزأة، وتُبطل الجلسات من الخادم عند الحاجة.
- استرجاع PIN لا يكشف ما إذا كان رقم الهاتف موجوداً.
- لا تُنشر مفاتيح الخدمة أو أرقام الإدارة الداخلية أو بيانات المستخدمين في المستودع.

### التقنيات

Flutter Web/PWA · Dart · Supabase PostgreSQL · دوال RPC ذات `SECURITY DEFINER` ومنح مضبوطة · Vercel.

### التشغيل المحلي

المتطلبات: Flutter مع Dart SDK يطابق `pubspec.yaml` (`^3.11.5`)، وDocker Desktop لتشغيل Supabase المحلي.

PowerShell:

```powershell
git clone https://github.com/Eminou122/Zad_Al_Mahdara.git
cd Zad_Al_Mahdara
flutter pub get

flutter run -d chrome `
  --dart-define=SUPABASE_URL=YOUR_SUPABASE_URL `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

يجب استخدام مفتاح anon/publishable فقط. لا تضع الأسرار في Git. يمكن تشغيل التطبيق دون مفاتيح في وضع العرض التجريبي.

```powershell
flutter analyze
flutter test
flutter build web --release
supabase start
supabase db reset
supabase test db
```

### بنية المشروع

```text
lib/       واجهة Flutter، المسارات، الخدمات، والنماذج حسب الميزة
supabase/  migrations واختبارات pgTAP لعقود قاعدة البيانات والأمان
test/      اختبارات Flutter للوحدات والواجهات والتدفقات
web/       غلاف Flutter Web/PWA
assets/    الشعار والأصول المتتبعة
```

### المساهمة

أنشئ فرعاً، اجعل التغيير مركزاً، وشغّل `flutter analyze` و`flutter test` قبل فتح Pull Request. حافظ على RTL، وطبقة RPC-only، وعدم تسجيل الأسرار أو بيانات PIN. أرفق خطوات التحقق والنتائج، وبلّغ عن المشاكل عبر Issues مع وصف واضح للخطوات والبيئة.

### الحالة والإصدار

الإصدار المقبول الحالي هو `v1.0.0`، والإنتاج متاح على [zad-al-mahdara.online](https://www.zad-al-mahdara.online/). يتضمن المستودع المهاجرات من 001 إلى 050 والاختبارات المرتبطة بها.

### التواصل

للاستفسارات والمساعدة المتعلقة بالتطبيق عبر واتساب: **+222 49 41 34 35**.

## English

### Overview

Zad Al-Mahdara is a Flutter Web/PWA for mahadra students and small shared-living teams. It brings team turns, shared purchases, budgets, messages, announcements, and notifications into one calm workspace — so “whose turn is it?” does not need a detective story.

### Why it exists

Shared routines often live across chat messages, memory, and scattered notes. That makes missed turns, unclear spending, and duplicate purchases easy. Zad Al-Mahdara keeps the operational record close to the people using it: who is next, what was purchased, what was spent, and what still needs attention.

### Core features

- **Team management:** create teams, order members, and support both registered and manually entered members.
- **Daily turns:** rotate breakfast, lunch, and dinner duties; members without accounts can use a WhatsApp confirmation workflow.
- **Budgets and expenses:** manage budget plans, manual expenses, subscriptions, and authoritative totals.
- **Purchases:** configure recurring/daily purchases, inspect nested occurrence history, and permanently delete one or many records.
- **Messaging:** team conversations, join-request conversations, and announcements.
- **Notifications:** grouped cards, unread state, counts, deletion, and context-aware navigation.
- **Security:** custom PIN authentication, forgotten-PIN reset, revocable sessions, and separate support/admin contact paths.
- **Experience:** Arabic RTL, responsive layouts, and practical support for small screens and low bandwidth.

### Typical workflow

1. A leader creates a team and orders its members.
2. The app assigns the next breakfast, lunch, or dinner turn.
3. The team records a budget, manual expenses, subscriptions, or recurring purchases.
4. A member confirms the work, or an account-less participant follows the WhatsApp flow.
5. The team reviews history, messages, announcements, and grouped notifications without a broad reload.

### How it works in 60 seconds

```text
Create a team → Add registered or manual members → Order the members
→ Start today’s turn → Notify in-app or through WhatsApp → Confirm completion
→ Track purchases, expenses, subscriptions, notifications, and history
```

### Architecture

```text
User → Flutter Web/PWA → custom-session RPC layer → Supabase PostgreSQL
```

The frontend uses RPC calls rather than direct table reads. PostgreSQL functions validate the custom session token server-side, with RLS enabled and controlled `SECURITY DEFINER` grants. Vercel hosts the web deployment.

### Security model

The app does not use Supabase Auth. It uses a custom `session_token`, stores only the client session token locally, and keeps PIN hashes and privileged database credentials out of the frontend. Login errors are deliberately generic, sessions can be revoked, and the forgotten-PIN flow avoids account-existence disclosure. Never commit secrets or service-role keys.

### Local setup

The project requires a Flutter/Dart toolchain compatible with `pubspec.yaml` (`^3.11.5`). Docker Desktop is required for the local Supabase stack.

```powershell
git clone https://github.com/Eminou122/Zad_Al_Mahdara.git
cd Zad_Al_Mahdara
flutter pub get
flutter run -d chrome `
  --dart-define=SUPABASE_URL=YOUR_SUPABASE_URL `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

Use an anon/publishable key only and keep values out of Git. Useful verification commands:

```powershell
flutter analyze
flutter test
flutter build web --release
supabase start
supabase db reset
supabase test db
```

### Testing and quality

The repository contains a Flutter widget/unit regression suite, pgTAP SQL security and contract tests, responsive RTL coverage, analyzer checks, and release web builds. Run the commands above before submitting a change; test totals evolve as the product grows.

### Project structure

`lib/` contains the Flutter application, routing, services, domain models, and feature screens. `supabase/` contains numbered migrations and database tests. `test/` contains Flutter tests. `web/` contains the web shell, and `assets/` contains tracked visual assets.

### Deployment and release status

Production is deployed to [www.zad-al-mahdara.online](https://www.zad-al-mahdara.online/). The verified repository release tag is [`v1.0.0`](https://github.com/Eminou122/Zad_Al_Mahdara/releases/tag/v1.0.0). The current database migration history reaches 050.

### Contributing

Create a focused branch, preserve the RPC-only and Arabic RTL architecture, avoid secrets, run analyzer/tests, and open a Pull Request with verification evidence. Keep changes small enough that another maintainer can understand them before coffee gets cold.

### Support

For application questions and help, contact the public WhatsApp support number: **+222 49 41 34 35**.

## Français

### Présentation

Zad Al-Mahdara est une application Flutter Web/PWA destinée aux étudiants des mahadras et aux petites équipes qui partagent les repas et les achats. Elle réunit les tours quotidiens, le budget, les achats, les messages, les annonces et les notifications dans un espace clair — sans transformer le déjeuner en réunion de comité.

### Le problème résolu

Quand les tours et les dépenses sont répartis entre la mémoire, les discussions et des notes isolées, les oublis et les doublons arrivent vite. L’application conserve un historique commun : qui passe ensuite, ce qui a été acheté, ce qui a été dépensé et ce qui demande une action.

### Fonctionnalités principales

- **Gestion des équipes :** création d’équipes, ordre des membres, membres inscrits et membres ajoutés manuellement.
- **Tours quotidiens :** rotation pour le petit-déjeuner, le déjeuner et le dîner, avec un parcours de confirmation WhatsApp pour les personnes sans compte.
- **Budget et dépenses :** plans budgétaires, dépenses manuelles, abonnements et totaux faisant autorité.
- **Achats :** achats récurrents/quotidiens, historique imbriqué des occurrences et suppression définitive individuelle ou groupée.
- **Messagerie :** conversations d’équipe, conversations liées aux demandes d’adhésion et annonces.
- **Notifications :** cartes regroupées, état non lu, compteurs, suppression et navigation vers le bon contexte.
- **Sécurité :** authentification PIN personnalisée, récupération d’un PIN oublié, sessions révocables et séparation des contacts de support et d’administration.
- **Interface :** RTL arabe, mise en page responsive et attention portée aux petits écrans et aux connexions lentes.

### Parcours utilisateur

1. Le responsable crée l’équipe et ordonne ses membres.
2. L’application désigne la personne du prochain petit-déjeuner, déjeuner ou dîner.
3. L’équipe configure un budget, des dépenses, des abonnements ou des achats récurrents.
4. Un membre confirme l’opération, ou un participant sans compte utilise le parcours WhatsApp.
5. L’équipe consulte l’historique, les messages, les annonces et les notifications regroupées.

### Comment ça marche en 60 secondes ?

```text
Créer une équipe → Ajouter des membres inscrits ou manuels → Les ordonner
→ Démarrer le tour du jour → Notifier dans l’application ou par WhatsApp
→ Confirmer l’achèvement → Suivre achats, dépenses, abonnements, notifications et historique
```

### Architecture

```text
Utilisateur → Flutter Web/PWA → couche RPC à session personnalisée → Supabase PostgreSQL
```

Le frontend accède aux données uniquement par RPC. Les fonctions PostgreSQL valident la session côté serveur, avec RLS activé et des droits `SECURITY DEFINER` contrôlés. Le déploiement Web est hébergé par Vercel.

### Sécurité

Supabase Auth n’est pas utilisé. L’application s’appuie sur un `session_token` personnalisé, des sessions révocables et des PIN hachés. Les erreurs de connexion restent génériques, la récupération du PIN ne révèle pas l’existence d’un compte, et les clés privilégiées ne doivent jamais être exposées au frontend ou commitées.

### Installation locale

Il faut un environnement Flutter/Dart compatible avec `pubspec.yaml` (`^3.11.5`) et Docker Desktop pour Supabase local.

```powershell
git clone https://github.com/Eminou122/Zad_Al_Mahdara.git
cd Zad_Al_Mahdara
flutter pub get
flutter run -d chrome `
  --dart-define=SUPABASE_URL=YOUR_SUPABASE_URL `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

Utilisez uniquement une clé anon/publishable et ne commitez jamais de secret. Pour vérifier le projet :

```powershell
flutter analyze
flutter test
flutter build web --release
supabase start
supabase db reset
supabase test db
```

### Tests et qualité

Le dépôt comprend une suite Flutter de régression widget/unitaire, des tests SQL pgTAP de sécurité et de contrats, une couverture responsive RTL, l’analyse statique et la construction Web de release. Les nombres de tests peuvent évoluer avec le projet.

### Structure du projet

`lib/` contient l’application Flutter, le routage, les services, les modèles et les écrans. `supabase/` contient les migrations numérotées et les tests de base de données. `test/` contient les tests Flutter, `web/` l’enveloppe Web et `assets/` les ressources suivies.

### Déploiement et état de la version

La production est disponible sur [www.zad-al-mahdara.online](https://www.zad-al-mahdara.online/). La version vérifiée est [`v1.0.0`](https://github.com/Eminou122/Zad_Al_Mahdara/releases/tag/v1.0.0), avec un historique de migrations allant jusqu’à 050.

### Contribution

Créez une branche dédiée, gardez les changements ciblés, préservez le RTL arabe et l’architecture RPC-only, n’exposez aucun secret, puis lancez l’analyse et les tests avant d’ouvrir une Pull Request avec les preuves de vérification.

### Support

Pour toute question ou demande d’aide concernant l’application : WhatsApp public **+222 49 41 34 35**.

---

Built with Flutter, PostgreSQL, teamwork, and fewer “who was supposed to buy that?” messages.
