# Module 01 - Demo Guide: Identity

Presentation: [AZ-104T00A-ENU-PowerPoint_01.pptx](./AZ-104T00A-ENU-PowerPoint_01.pptx).

This guide is for instructors to demonstrate the activities during the workshop and for participants to repeat them afterward in a tenant they control. Use a dedicated non-production tenant for hands-on steps.

## Before you begin

- Use the workshop tenant or a dedicated non-production tenant that you own or are authorized to administer. Before making any change, confirm the active directory in **Entra ID > Overview**.
- Use an Azure subscription you are authorized to access for the subscription-viewing step. The identity demos do not require you to deploy Azure resources.
- Do not modify production environments, MFA or Conditional Access policies, or settings that affect an organizational tenant.
- Do not display or save passwords, verification codes, recovery information, tenant IDs, or real user data.
- Microsoft Entra roles and Azure RBAC roles are separate. The **Contributor** role on an Azure subscription does not necessarily allow you to create directory users.
- Use the names shown in the guide and record the objects you create so you can identify them during cleanup. If a named object already exists, stop and verify it before proceeding. Create or delete only objects you created; never select **Permanent delete** or delete an existing object.

## Demo 1: Identify the tenant, domain, and subscription

**Slides:** 6–9, 17–18 · **Time:** about 10 minutes · **Mode:** read-only

1. In the [Microsoft Entra admin center](https://entra.microsoft.com), open **Entra ID > Overview** and identify the active directory. Do not copy or share its identifiers.
2. Open **Entra ID > Domain names** and identify the tenant's primary domain, usually ending in `onmicrosoft.com`. Do not add a domain or change the primary domain.
3. In the [Azure portal](https://portal.azure.com), open **Subscriptions** and identify a subscription you are authorized to view. Explain that a subscription is a boundary for Azure resource management and billing; it is not the same as a tenant.
4. If you have read access, open **Billing > Licenses** in the [Microsoft 365 admin center](https://admin.microsoft.com). Show only information you are authorized to share and explain that a Microsoft 365 license is not automatically included with every Azure subscription. If you do not have access, use the plans table on slide 9.

**Check:** You can distinguish a tenant, domain, subscription, and license. No resources or settings need to be created or changed.

## Demo 2: Create and manage a user

**Slides:** 14–15, 23–24 · **Time:** about 15 minutes · **Mode:** create objects only in an authorized non-production tenant

1. Open **Entra ID > Users > All users > New user > Create new user**.
2. Create the test user `az104-m01-user01`. Choose an existing domain in the tenant and enter **Display name** `AZ104 M01 User01`. Keep the account enabled and use a password that meets the tenant's policy; do not display it.
3. Select **Review + create > Create**. Open the user and check the user type and properties. If you plan to try the dynamic-groups extension, set **Department** to `AZ104-M01-Lab`.
4. **Optional: external user.** If the tenant's settings permit it, you may select **New user > Invite external user** and invite an account you control or whose owner has explicitly agreed to participate. An invitation sends an actual email; do not use a dummy address.
5. **Optional: restore.** To practice recovery, delete only the test user you created, then restore it from **Users > Deleted users**. Do this only in a non-production tenant and restore it during the period shown in the portal. Do not permanently delete it.

**Check:** The test user appears in **All users** with the configured properties. Inviting a guest does not grant that guest permissions on an Azure subscription.

## Demo 3: Security group and membership

**Slides:** 16, 18, 23–24 · **Time:** about 15 minutes · **Mode:** create objects only in your authorized non-production tenant

1. Open **Entra ID > Groups > All groups > New group**.
2. Select **Group type: Security**, enter `az104-m01-security`, and choose **Membership type: Assigned**. Leave **Microsoft Entra roles can be assigned to the group** set to **No**.
3. Add the test user as a **Member** and your authorized administrator or test account as an **Owner**, then create the group.
4. Open the group and check **Members** and **Owners**. Remove and re-add the test user to demonstrate assigned membership.

**Optional extension: Dynamic User.** Do this only in a non-production tenant you are authorized to administer, and after confirming that licensing and permissions are suitable. Create a separate **Security** group named `az104-m01-dynamic` with **Dynamic User** membership. Under **Add dynamic query > Edit rule syntax**, replace `<tenant-domain>` with the verified domain used by the test user:

```text
(user.department -eq "AZ104-M01-Lab") and (user.userPrincipalName -eq "az104-m01-user01@<tenant-domain>")
```

Validate that the rule matches only the test user before saving. Membership processing may be delayed; check its status before concluding that the rule failed. If the option or required license is unavailable, skip this extension and continue with **Assigned**.

**Check:** Assigned membership is managed manually. Dynamic membership is based on user properties; do not add members manually or use a dynamic rule to grant sensitive permissions.

## Demo 4: SSPR overview

**Slide:** 10 · **Time:** about 5 minutes · **Mode:** read-only

Open **Entra ID > Password reset** and show the user scope and authentication-method requirements without saving changes. Explain that self-service password reset depends on the configured scope, suitable licensing, and user registration for the required authentication methods.

To repeat an actual reset, use an isolated non-production tenant that you are authorized to administer and a test account you control. Do not change settings in an organizational tenant, select **All**, or enable **Password writeback** for this demo.

## Optional presentation topics

- **Slide 20: Bulk updates.** You may show the CSV template only. Do not export real user data or perform an import during the demo.
- **Slide 21: Administrative units.** Explain that administrative units scope management to part of a directory. Do not create one or assign administrative roles for this demo.
- **Slide 8: Active Directory Domain Services comparison.** Focus on the differences shown on the slide; do not set up on-premises infrastructure.

## Cleanup

Delete only the test users and groups you created, after confirming their names. Keep a test user if you need it for another demo; otherwise remove it according to your tenant's retention and cleanup requirements. Do not delete pre-existing users, built-in groups, or objects you do not recognize.

## References

- [Create, invite, and delete users](https://learn.microsoft.com/en-us/entra/fundamentals/how-to-create-delete-users)
- [Manage groups](https://learn.microsoft.com/en-us/entra/fundamentals/how-to-manage-groups)
- [Dynamic group membership: rules and licensing](https://learn.microsoft.com/en-us/entra/identity/users/groups-dynamic-membership)
- [Self-service password reset](https://learn.microsoft.com/en-us/entra/identity/authentication/tutorial-enable-sspr)
- [Administrative units](https://learn.microsoft.com/en-us/entra/identity/role-based-access-control/administrative-units)
