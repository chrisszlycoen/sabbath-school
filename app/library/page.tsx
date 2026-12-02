import { getI18n } from "@/lib/i18n/server";
import { PageHeader } from "@/components/page-header";
import { NotebookShelf } from "@/components/notebook/notebook";
import { LibraryView } from "@/components/library/library-view";
import { getSessionUser } from "@/lib/auth";
import { PHOTOS } from "@/lib/photos";

export const dynamic = "force-dynamic";

export const metadata = {
  title: "Your library",
  description:
    "Bookmarks, favourites, private notes, reading history and lesson progress — saved on this device, and to your account when signed in.",
};

export default async function LibraryPage() {
  const { t } = await getI18n();
  const user = await getSessionUser();

  return (
    <div>
      <PageHeader
        eyebrow="Personal"
        title={t("Your library")}
        description={t("Keep your bookmarks, notes and reading history together.")}
        photo={PHOTOS.library}
      />
      <div className="mx-auto max-w-4xl px-4 py-8 sm:px-6">
        <NotebookShelf />
        <LibraryView user={user} />
      </div>
    </div>
  );
}
