import Book from "@/app/interfaces/Book";
import Image from "next/image";

interface ReadingSectionProps {
    /** undefined while loading, null if the bookshelf could not be loaded */
    books: Book[] | null | undefined;
}

const emptyMessage = (books: ReadingSectionProps['books']): string => {
    if (books === undefined) return 'Loading my bookshelf...';
    if (books === null) return "My bookshelf isn't available right now. Please check back later.";
    return 'No books to display.';
};

const stripHtmlTags = (html: string): string => {
    return html.replace(/<[^>]*>/g, '');
};

const hasValidCover = (book: Book): boolean => {
    return Boolean(book.cover && book.cover.trim() !== '' && !book.cover.includes('nophoto'));
};

function BookCover({ book }: { book: Book }) {
    if (hasValidCover(book)) {
        return (
            <Image
                src={book.cover}
                alt={`${book.title} cover`}
                width={180}
                height={270}
                className="reading-card__image"
            />
        );
    }

    return (
        <div className="reading-card__placeholder">
            <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="rgb(163, 163, 163)" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
                <path d="M4 19.5v-15A2.5 2.5 0 0 1 6.5 2H20v20H6.5a2.5 2.5 0 0 1 0-5H20" />
            </svg>
            <span className="reading-card__placeholder-title">{book.title}</span>
        </div>
    );
}

export function ReadingSection({ books }: ReadingSectionProps) {
    return (
        <section id="reading">
            <p className="section__text__p1">What I&apos;m Reading</p>
            <h1 className="title">Bookshelf</h1>
            <div className="reading-list">
                {!books?.length ? (
                    <p className="section__text__p2" style={{ textAlign: 'center', marginTop: '2rem' }}>
                        {emptyMessage(books)}
                    </p>
                ) : (
                    books.map((book) => (
                        <div key={book.bookId} className="details-container color-container reading-card">
                            <a href={book.link} target="_blank" rel="noopener noreferrer" className="reading-card__cover">
                                <BookCover book={book} />
                            </a>
                            <h3 className="reading-card__title">{book.title}</h3>
                            <p className="reading-card__author">by {book.author}</p>
                            {book.description && (
                                <p className="reading-card__description">
                                    {stripHtmlTags(book.description).slice(0, 120)}
                                    {stripHtmlTags(book.description).length > 120 ? '...' : ''}
                                </p>
                            )}
                            <div className="btn-container" style={{ marginTop: 'auto' }}>
                                <button
                                    className="btn btn-color-2 project-btn"
                                    onClick={() => window.open(book.link, '_blank')}
                                >
                                    Goodreads
                                </button>
                            </div>
                        </div>
                    ))
                )}
            </div>
            <Image
                src="/assets/arrow.png"
                alt="Arrow icon"
                className="icon arrow"
                width={30}
                height={30}
                onClick={() => window.location.href = '#contact'}
                style={{ cursor: 'pointer' }}
            />
        </section>
    );
}