# Verified workflows

These diagrams describe flows implemented in the current Flutter application and Supabase migrations. Arabic labels match the user-facing terminology where useful.

## Forgotten PIN reset — استرجاع PIN المنسي

```mermaid
flowchart LR
  A[Forgot PIN / نسيت PIN] --> B[Submit phone]
  B --> C[Generic response]
  C --> D[Admin issues one-time code]
  D --> E[User submits code + new PIN]
  E --> F[Server validates expiry and binding]
  F --> G[Revoke old sessions]
  G --> H[New session]
```

## Team creation and ordered members — إنشاء فريق وترتيب الأعضاء

```mermaid
flowchart LR
  A[Create team] --> B[Add registered members]
  A --> C[Add manual members]
  B --> D[Set member order]
  C --> D
  D --> E[Save team]
```

Manual members are member records with a name and phone; they are not team roles.

## Registered daily role — دور اليوم للأعضاء المسجلين

```mermaid
flowchart LR
  A[Start daily role / بدء دور اليوم] --> B[Server selects next ordered member]
  B --> C[In-app notification]
  C --> D[Member confirms]
  D --> E[Complete daily role / تم إكمال دور اليوم]
```

The meal wording is breakfast, lunch, or dinner (الفطور، الغداء، العشاء).

## Manual member through WhatsApp — العضو اليدوي عبر واتساب

```mermaid
flowchart LR
  A[Start role] --> B[Create public confirmation token]
  B --> C[Share WhatsApp link]
  C --> D[Manual member confirms publicly]
  D --> E[Server records completion]
```

## Available-team join conversation — محادثة طلب الانضمام

```mermaid
flowchart LR
  A[Browse available teams / الفرق المتاحة] --> B[Send join request]
  B --> C[Conversation with leader]
  C --> D[Leader replies]
  D --> E[Member receives notification]
```

## Recurring purchase lifecycle — دورة المشتريات اليومية

```mermaid
flowchart LR
  A[Configure daily purchase / المشتريات اليومية] --> B[Expected occurrence]
  B --> C{Outcome}
  C -->|Purchased| D[Expense + history record]
  C -->|Skipped| E[History status]
  D --> F[Summary count, total, latest date]
  E --> F
```

## Permanent deletion — الحذف النهائي الفردي والجماعي

```mermaid
flowchart LR
  A[Select one or many records] --> B[3-second confirmation]
  B --> C[Owner-authorized RPC]
  C --> D[Atomic delete of linked rows]
  D --> E[Authoritative overview and history]
  E --> F[Update only affected UI group]
```

Deletion is permanent. The frontend does not perform financial arithmetic or direct table writes.
